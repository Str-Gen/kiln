"""Finite-grid samplers for four common count laws."""
from std.bit import count_leading_zeros
from std.math import exp, floor, frexp, isfinite, lgamma, log, log1p, sqrt
from ._gamma_sample import _GammaCore
from ._special import _stirling_correction
from .continuous_distribution import DistributionError
from .continuous_sampling import _unit_uniform
from .random_engines import RandomWordEngine, random_bits
from .random_sampler import RandomSampler


struct GeometricSampler(ImplicitlyCopyable, RandomSampler):
    """Count failures before one success. Own just the probability and log.

    O(1) time and space apart from sourcing uniform bits. Extremely
    small probabilities can give results above Int.max. No cached draws.
    """

    comptime Output = Int
    var _p: Float64
    var _log: Float64

    def __init__(out self, p: Float64) raises DistributionError:
        """Accept finite success probabilities in (0,1]."""
        if not (p > 0 and p <= 1):
            raise DistributionError.invalid_probability
        self._p = p
        self._log = log1p(-p) if p < 1 else 0

    def from_unit(self, u: Float64) raises DistributionError -> Int:
        """Map [0,1) by floor(log(1-u)/log(1-p)). Exact for p=1/2.

        At a probability jump, a uniform exactly on the boundary starts
        the next cell. For general p, rounding of the logs and quotient
        can change the cell at or very near a jump.
        """
        if not (u >= 0 and u < 1):
            raise DistributionError.invalid_probability
        if u < self._p:
            return 0
        if self._p == 0.5:
            # Subtraction is exact for 1/2 <= u < 1. Keep exponent
            # boundaries distinct from their immediate predecessors.
            var parts = frexp(1 - u)
            return Int(parts[0] == 0.5) - Int(parts[1])
        var k = log1p(-u) / self._log
        if not isfinite(k) or k >= Float64(Int.max):
            raise DistributionError.result_too_large
        return Int(k)

    def sample[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Int:
        """Draw using one 53-bit unit, or none when p is one."""
        if self._p == 1:
            return 0
        var bits = random_bits[53](engine)
        if self._p == 0.5:
            # Leading ones before the first zero on this 53-bit grid.
            # The sentinel caps the all-ones case at 53.
            return Int(count_leading_zeros(((~bits) << 11) | 1024))
        # Here 1-u is exactly representable even near zero. For
        # arbitrary inputs from_unit instead uses log1p.
        var u = Float64(bits) / 9007199254740992
        var k = log(1 - u) / self._log
        if not isfinite(k) or k >= Float64(Int.max):
            raise DistributionError.result_too_large
        return Int(k)


def _next_mass[
    binomial: Bool
](mass: Float64, i: Int, n: Int, scale: Float64) -> Float64:
    comptime if binomial:
        return mass * (Float64(n - i + 1) * scale / Float64(i))
    else:
        return mass * scale / Float64(i)


@inline(.never)
def _upper_cell[
    binomial: Bool
](tail: Float64, first: Float64, n: Int, scale: Float64) -> Int:
    # Mean below 11. The Chernoff bound (e*11/96)^96 is below
    # 1e-48. Accumulating from above avoids cancellation at 1-2^-53.
    var weights = Array[Float64, 96](fill=0)
    weights[0] = first
    var last = min(n, 95)
    for i in range(1, last + 1):
        weights[i] = _next_mass[binomial](weights[i - 1], i, n, scale)
    var s = Float64(0)
    for i in range(last, 0, -1):
        s += weights[i]
        if s > tail:
            return i
    return 0


def _invert[
    binomial: Bool
](var u: Float64, first: Float64, n: Int, scale: Float64) -> Int:
    if u > 0.999999:
        return _upper_cell[binomial](1 - u, first, n, scale)
    var mass = first
    var i = 0
    while u > mass and i < min(n, 95):
        u -= mass
        i += 1
        mass = _next_mass[binomial](mass, i, n, scale)
    return i


struct _Hat(ImplicitlyCopyable):
    # Shared transformed rejection geometry for BTRD and PTRD. The
    # central rectangle takes one unit. The two outer strips recycle
    # its unused area by transforming a second unit.
    var a: Float64
    var b: Float64
    var area: Float64
    var height: Float64

    def __init__(out self):
        self.a = 0
        self.b = 0
        self.area = 0
        self.height = 0

    def __init__(out self, *, rate: Float64):
        self.b = 0.931 + 2.53 * sqrt(rate)
        self.a = 0.02483 * self.b - 0.059
        self.area = 1.1239 + 1.1328 / (self.b - 3.4)
        self.height = 0.9277 - 3.6224 / (self.b - 2)

    def __init__(out self, *, sigma: Float64, p: Float64):
        self.b = 1.15 + 2.53 * sigma
        self.a = 0.0248 * self.b + 0.01 * p - 0.0873
        self.area = (2.83 + 5.1 / self.b) * sigma
        self.height = 0.92 - 4.2 / self.b

    def proposal[
        E: RandomWordEngine, //, binomial: Bool
    ](self, mut engine: E, mean: Float64, limit: Int) -> Tuple[Int, Float64]:
        # A negative count rejects. A zero height accepts immediately.
        var v = _unit_uniform(engine)
        var u: Float64
        if v <= 0.86 * self.height:
            # This strip lies entirely within the support by the
            # minimum variance or rate of the selected rejection law.
            u = v / self.height - 0.43
            return self._position[binomial](u, 0.5 - abs(u), mean, limit), 0
        if v >= self.height:
            u = _unit_uniform(engine) - 0.5
        else:
            var x = v / self.height - 0.93
            u = (-0.5 if x < 0 else 0.5) - x
            v = self.height * _unit_uniform(engine)
        var gap = 0.5 - abs(u)
        if gap <= 0:
            return -1, 0
        comptime if not binomial:
            if gap < 0.013 and v > gap:
                return -1, 0
        return self._position[binomial](u, gap, mean, limit), v * self.area / (
            self.a / (gap * gap) + self.b
        )

    @inline(.always)
    def _position[
        binomial: Bool
    ](self, u: Float64, gap: Float64, mean: Float64, limit: Int) -> Int:
        # Floor the much smaller displacement before adding the integral
        # part. Near 2^40 a half-ulp error in the sum can change a count.
        var base = floor(mean)
        var displacement = (
            (2 * self.a / gap + self.b) * u
            + (mean - base)
            + (0.5 if binomial else 0.445)
        )
        var value = base + floor(displacement)
        if value < 0 or value >= Float64(limit) + 1:
            return -1
        return Int(value)


comptime _LOG_SQRT_TAU = Float64(0.91893853320467274178)


def _correction(x: Float64) -> Float64:
    # Factorial correction at x=k+1. Use the existing Bernoulli
    # coefficients and evaluate the few small arguments directly.
    if x >= 10:
        return _stirling_correction[1, 5](1 / x)
    return lgamma(x) - (x - 0.5) * log(x) + x - _LOG_SQRT_TAU


struct BinomialSampler(ImplicitlyCopyable, RandomSampler):
    """Success count from independent Bernoulli trials.

    Construction and storage are O(1). Sampling uses inversion for a
    reflected mode below 11 and transformed rejection otherwise.
    Expected O(1) work with an independent uniform word source.
    """

    comptime Output = Int
    var _n: Int
    var _flip: Bool
    var _mode: Int
    var _mean: Float64
    var _odds: Float64
    var _first: Float64
    var _hat: _Hat

    def __init__(out self, trials: Int, p: Float64) raises DistributionError:
        """Check 0…2^31−1 trials then a finite probability in [0,1]."""
        if trials < 0 or trials > 2147483647:
            raise DistributionError.invalid_trials
        if not (p >= 0 and p <= 1):
            raise DistributionError.invalid_probability
        self._n = trials
        self._flip = p > 0.5
        var small = min(p, 1 - p)
        self._mode = Int(Float64(trials + 1) * small)
        self._mean = Float64(trials) * small
        self._odds = small / (1 - small)
        self._first = 0
        self._hat = _Hat()
        if self._mode < 11:
            self._first = exp(Float64(trials) * log1p(-small))
        else:
            self._hat = _Hat(sigma=sqrt(self._mean * (1 - small)), p=small)

    def _accept(self, k: Int, v: Float64) -> Bool:
        var m = self._mode
        var n = self._n
        var r = self._odds
        if abs(k - m) <= 15:
            var ratio = Float64(1)
            for i in range(min(m, k) + 1, max(m, k) + 1):
                ratio *= Float64(n - i + 1) * r / Float64(i)
            return v <= ratio if k >= m else v * ratio <= 1
        # Log of P(k)/P(m), written in ratios to avoid subtracting
        # two large log factorials. Keep m-k exact in the largest term.
        var km = Float64(k + 1)
        var mm = Float64(m + 1)
        var a = Float64(n - m + 1)
        var b = Float64(n - k + 1)
        var log_ratio = (mm - 0.5) * log(mm / (r * a)) + (km - 0.5) * log(
            b * r / km
        )
        log_ratio += Float64(n + 1) * log1p(Float64(k - m) / b)
        log_ratio += (
            _correction(mm) + _correction(a) - _correction(km) - _correction(b)
        )
        return log(v) <= log_ratio

    def sample[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Int:
        """Consume no bits at a point mass. Cap rejection at 256 attempts."""
        var k: Int
        if self._mean == 0:
            return self._n if self._flip else 0
        if self._mode < 11:
            k = _invert[True](
                _unit_uniform(engine), self._first, self._n, self._odds
            )
        else:
            for _ in range(256):
                var (candidate, v) = self._hat.proposal[True](
                    engine, self._mean, self._n
                )
                if candidate >= 0 and (v == 0 or self._accept(candidate, v)):
                    return self._n - candidate if self._flip else candidate
            raise DistributionError.convergence_failure
        return self._n - k if self._flip else k


struct PoissonSampler(ImplicitlyCopyable, RandomSampler):
    """Poisson counts using inversion below ten and PTRD above.

    Constant storage and setup. Expected O(1) work with independent
    uniform engine words. Rates are bounded to preserve unit spacing.
    """

    comptime Output = Int
    var _rate: Float64
    var _first: Float64
    var _hat: _Hat

    def __init__(out self, rate: Float64) raises DistributionError:
        """Accept a finite mean in [0,2^40]. Zero is a point mass."""
        if not (rate >= 0 and rate <= 1099511627776.0):
            raise DistributionError.invalid_rate
        self._rate = rate
        self._first = exp(-rate) if rate < 10 else 0
        self._hat = _Hat(rate=rate) if rate >= 10 else _Hat()

    def _accept(self, k: Int, v: Float64) -> Bool:
        var x = Float64(k)
        if k < 10:
            # Direct probabilities for the short lower tail. The
            # logarithmic form remains valid after exp(-rate) underflows.
            if self._rate <= 512:
                var prob = exp(-self._rate)
                for i in range(1, k + 1):
                    prob *= self._rate / Float64(i)
                return v <= prob
            return log(v) <= x * log(self._rate) - self._rate - lgamma(x + 1)
        var delta = self._rate - x
        var ratio = delta / x
        # The series error below 2^-8 is bounded by the first
        # omitted term divided by 1-|ratio|. At small displacements
        # avoid subtracting the first-order terms altogether.
        var bound: Float64
        if abs(ratio) < 0.00390625:
            var factor = Float64(-0.125)
            comptime for j in range(7, 1, -1):
                factor = factor * ratio + Float64(1 if j % 2 else -1) / Float64(
                    j
                )
            bound = (
                0.5 * ratio + (x + 0.5) * ratio * ratio * factor - _LOG_SQRT_TAU
            )
        else:
            bound = (x + 0.5) * log1p(ratio) - delta - _LOG_SQRT_TAU
        bound -= _stirling_correction[1, 5](1 / x)
        return log(v * sqrt(self._rate)) <= bound

    def sample[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Int:
        """Draw a count. Raise convergence_failure after 256 rejections."""
        if self._rate == 0:
            return 0
        if self._rate < 10:
            return _invert[False](
                _unit_uniform(engine), self._first, Int.max, self._rate
            )
        for _ in range(256):
            var (candidate, v) = self._hat.proposal[False](
                engine, self._rate, Int.max
            )
            if candidate >= 0 and (v == 0 or self._accept(candidate, v)):
                return candidate
        raise DistributionError.convergence_failure


struct NegativeBinomialSampler(ImplicitlyCopyable, RandomSampler):
    """Failures before a given integer number of successes.

    Small shapes and means above 2^36 sum geometric waiting times
    in O(successes) expected work. Other draws use a gamma–Poisson
    mixture in expected O(1) time. All operations use O(1) storage.
    """

    comptime Output = Int
    var _r: Int
    var _wait: GeometricSampler
    var _mix: _GammaCore
    var _scale: Float64

    def __init__(out self, successes: Int, p: Float64) raises DistributionError:
        """Check 1…1,000,000 successes and finite p in (0,1] in O(1)."""
        if successes < 1 or successes > 1000000:
            raise DistributionError.invalid_trials
        self._r = successes
        self._wait = GeometricSampler(p)
        self._mix = _GammaCore(Float64(successes))
        self._scale = (1 - p) / p

    def sample[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Int:
        """Return the failure count or raise on overflow or failed rejection."""
        if self._scale == 0:
            return 0
        if self._r <= 8 or self._scale * Float64(self._r) > 68719476736.0:
            var total = 0
            for _ in range(self._r):
                var add = self._wait.sample(engine)
                if add > Int.max - total:
                    raise DistributionError.result_too_large
                total += add
            return total
        var rate = self._mix.draw(engine) * self._scale
        return PoissonSampler(rate).sample(engine)
