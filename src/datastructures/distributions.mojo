"""Checked distribution functions. See docs/distributions.md."""

from std.builtin.globals import global_constant
from std.collections import ImmSpan
from ._gaussian_coordinates import _POISSON_ORDER, _jacobian
from .bounds import upper_bound
from std.math import erfc, exp, isfinite, sqrt, log
from std.memory import bitcast
from ._compensated import _Compensated
from .continuous_distribution import (
    ContinuousDistribution,
    DistributionError,
    _check_scale,
)
from ._special import _wide_exp
from .inverse_error import _group as _inverse_error


def _standardize[
    width: SIMDLength, //
](x: SIMD[.float64, width], location: Float64, scale: Float64) -> SIMD[
    .float64, width
]:
    var distance = x - location
    var finite = isfinite(distance)
    if finite.reduce_and():
        return distance / scale
    # Finite operands can overflow subtraction only with opposite
    # signs. Here dividing first cannot cause cancellation.
    return finite.select(distance / scale, x / scale - location / scale)


def _mills_factor[
    width: SIMDLength, //
](r: SIMD[.float64, width]) -> SIMD[.float64, width]:
    # r = 1/z**2 with |z| >= 37.5. Integration by parts gives
    # a remainder bounded by the next term, 135135 / z**14.
    var scale = SIMD[.float64, width](10395)
    comptime for coefficient in [-945, 105, -15, 3, -1, 1]:
        scale = scale.fma(r, SIMD[.float64, width](Float64(coefficient)))
    return scale


def _normal_extreme(z: Float64, gain: Float64 = 1) -> Float64:
    # Called only for 37.5 <= z < 39.
    var scale = _mills_factor(1 / (z * z))
    scale *= (Float64(0.39894228040143267793994606) / z) * gain

    # Keep both factors normal until the final product so the result
    # only rounds into the subnormal range once.
    var quarter = -0.25 * z
    var e = quarter * z
    var residual = quarter.fma(z, -e)
    var root = exp(e)
    return (scale.fma(2 * residual, scale) * root) * root


def _normal_small(z: Float64) -> Float64:
    # Nonnegative standardized argument, possibly positive infinity.
    if z >= 39:
        return 0
    if z >= 37.5:
        return _normal_extreme(z)
    return erfc(z * Float64(0.70710678118654752440084436)) * 0.5


def _gaussian_tails[
    w: Int
](z: SIMD[.float64, w]) -> Tuple[SIMD[.float64, w], SIMD[.float64, w]]:
    comptime if w == 1:
        var tail = SIMD[.float64, w](_normal_small(abs(z[0])))
        return (tail, 1 - tail) if z[0] < 0 else (1 - tail, tail)
    var a = abs(z)
    var small = erfc(a * Float64(0.70710678118654752440)) * 0.5
    if a.ge(37.5).reduce_or():
        for j in range(w):
            if a[j] >= 37.5:
                small[j] = _normal_extreme(a[j]) if a[j] < 39 else 0
    return z.lt(0).select(small, 1 - small), z.lt(0).select(1 - small, small)


def _gaussian_quantile[
    w: Int, upper: Bool
](
    p: SIMD[.float64, w], location: Float64, scale: Float64
) raises DistributionError -> SIMD[.float64, w]:
    comptime V = SIMD[.float64, w]
    comptime sign = Float64(
        1.41421356237309504880 if upper else -1.41421356237309504880
    )
    try:
        var z = _inverse_error[w, True](2 * p, 0) * sign
        return z.fma(V(scale), V(location))
    except:
        raise DistributionError.convergence_failure


struct NormalDistribution(ContinuousDistribution, ImplicitlyCopyable):
    """Normal law with finite location and positive finite standard deviation.

    Construction, copies and scalar queries use constant time and space.
    Both quantile endpoints are signed infinities. No mutation.
    Use binary64 with gradual underflow.
    """

    var _mean: Float64
    var _scale: Float64

    def __init__(
        out self, mean: Float64 = 0, scale: Float64 = 1
    ) raises DistributionError:
        """Check mean before scale. Defaults to the standard normal."""
        if not isfinite(mean):
            raise DistributionError.invalid_location
        _check_scale(scale)
        self._mean = mean
        self._scale = scale

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        var z = _standardize(x, self._mean, self._scale)
        return _wide_exp[w](
            (-0.5 * z) * z - log(self._scale) - Float64(0.91893853320467274178)
        )

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        return _gaussian_tails[w](_standardize(x, self._mean, self._scale))

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        return _gaussian_quantile[w, upper](p, self._mean, self._scale)


def _normalize_counts(
    lower: Float64, upper: Float64, mass: Float64
) -> Tuple[Float64, Float64, Float64]:
    var total = lower + upper
    if lower < upper:
        var p = lower / total
        return p, 1 - p, mass / total
    var q = upper / total
    return 1 - q, q, mass / total


struct BinomialDistribution(ImplicitlyCopyable):
    """Count successes in n independent trials with the same probability.

    Check parameters once. Construction, copying and storage are O(1).
    Queries are read-only and use O(n+1) worst-case time, O(1) scratch.
    Every Int threshold is accepted. Tails are strict on the upper side.
    """

    comptime MAX_TRIALS = 1000000
    """Inclusive limit for the bounded direct recurrence."""

    var _trials: Int
    var _p: Float64

    def __init__(out self, trials: Int, p: Float64) raises DistributionError:
        """Check 0 <= trials <= MAX_TRIALS before finite p in [0,1]."""
        if trials < 0 or trials > Self.MAX_TRIALS:
            raise DistributionError.invalid_trials
        if not isfinite(p) or p < 0 or p > 1:
            raise DistributionError.invalid_probability
        self._trials = trials
        self._p = p

    def _evaluate(self, k: Int) -> Tuple[Float64, Float64, Float64]:
        var n = self._trials
        var p = self._p
        if k < 0:
            return 0, 1, 0
        if k > n:
            return 1, 0, 0
        if p == 0 or p == 1 or n == 0:
            var point = n if p == 1 else 0
            return Float64(k >= point), Float64(k < point), Float64(k == point)

        # Any common factor cancels. Scaling the mode by 2**512 keeps
        # even subnormal probabilities in normal intermediate range.
        var scale = bitcast[.float64](UInt64(1535) << 52)
        var mode = min(n, Int(Float64(n + 1) * p))
        var left = _Compensated()
        var right = _Compensated()
        var point = scale if mode == k else Float64(0)
        if mode <= k:
            left.add(scale)
        else:
            right.add(scale)
        comptime for up in [False, True]:
            var j = mode
            var weight = scale
            var steps = n - mode if up else mode
            for _ in range(steps):
                # For ratios near one, form the difference of numerator
                # and denominator as a single rounded multiply-add.
                var delta: Float64
                var denominator: Float64
                comptime if up:
                    delta = Float64(n + 1).fma(p, -Float64(j + 1))
                    denominator = Float64(j + 1).fma(-p, Float64(j + 1))
                else:
                    delta = Float64(n + 1).fma(-p, Float64(j))
                    denominator = Float64(n - j + 1) * p
                if delta >= -0.5 * denominator:
                    weight = weight.fma(delta / denominator, weight)
                else:
                    # Multiplying by the large weight first also protects
                    # subnormal p before the final normalization.
                    comptime if up:
                        weight = (weight * Float64(n - j) * p) / denominator
                    else:
                        weight = (
                            weight
                            * Float64(j).fma(-p, Float64(j))
                            / denominator
                        )
                j += 1 if up else -1
                if j == k:
                    point = weight
                if j <= k:
                    left.add(weight)
                    comptime if not up:
                        if weight <= 1e-23 * left.value():
                            break
                else:
                    right.add(weight)
                    comptime if up:
                        if weight <= 1e-23 * right.value():
                            break
                # At most a million remaining terms, all no larger.
                if weight < 1e-185:
                    break
        return _normalize_counts(left.value(), right.value(), point)

    def pmf(self, k: Int) -> Float64:
        """Return P(X = k), zero outside 0…n or on underflow."""
        return self._evaluate(k)[2]

    def tails(self, k: Int) -> Tuple[Float64, Float64]:
        """Return P(X <= k), P(X > k) together, allowing underflow to zero.

        Zero trials or p=0 gives a unit mass at zero. p=1 gives mass at n.
        """
        if k < 0:
            return 0, 1
        if k >= self._trials:
            return 1, 0
        var (p, q, _) = self._evaluate(k)
        return p, q

    def cdf(self, k: Int) -> Float64:
        """Return P(X <= k). See tails for endpoint behavior."""
        return self.tails(k)[0]

    def survival(self, k: Int) -> Float64:
        """Return P(X > k). See tails for endpoint behavior."""
        return self.tails(k)[1]


def _small_poisson(rate: Float64, k: Int) -> Tuple[Float64, Float64, Float64]:
    if rate >= 131072:
        # Even the largest supported k on this branch is below half
        # the mean. The lower tail is bounded by exp(-rate/8).
        return 0, 1, 0
    var mode = Int(rate)
    var scale = bitcast[.float64](UInt64(1535) << 52)
    var left = _Compensated()
    var right = _Compensated()
    var point = scale if mode == k else Float64(0)
    if mode <= k:
        left.add(scale)
    else:
        right.add(scale)
    comptime for up in [False, True]:
        var j = mode
        var weight = scale
        var steps = 262144 - mode if up else mode
        for _ in range(steps):
            comptime if up:
                j += 1
                weight = (weight * rate) / Float64(j)
            else:
                weight = (weight * Float64(j)) / rate
                j -= 1
            if j == k:
                point = weight
            if j <= k:
                left.add(weight)
                comptime if not up:
                    if weight <= 1e-23 * left.value():
                        break
            else:
                right.add(weight)
                comptime if up:
                    if weight <= 1e-23 * right.value():
                        break
            if weight < 1e-185:
                break
    return _normalize_counts(left.value(), right.value(), point)


def _large_poisson(rate: Float64, k: Int) -> Tuple[Float64, Float64, Float64]:
    # The CDF is the upper integral of exp(-t)*t**k/k! from rate.
    # Work in Gaussian coordinates centered at t=k.
    var count = Float64(k)
    var root = sqrt(count)
    var diff = rate - count
    if k > 1 << 53:
        # Keep low integer bits through subtraction, even at Int.max.
        diff = (rate - Float64(k & ~2047)) - Float64(k & 2047)
    if abs(diff) >= 48 * root:
        return Float64(diff < 0), Float64(diff > 0), 0

    # h = 2*(r-log(1+r))/r**2. The series avoids cancellation
    # and |r| < 3/16. Its removable singularity at zero has h=1.
    var r = diff / count
    var h = Float64(0)
    comptime for j in range(26):
        h = h.fma(-r, Float64(2) / Float64(27 - j))
    var z = (abs(diff) / root) * sqrt(h)
    if z >= 39:
        return Float64(diff < 0), Float64(diff > 0), 0

    comptime coefficients = _jacobian()
    ref c = global_constant[coefficients]()
    var scale = Float64(0.39894228040143267793994606) / root
    var decay = exp(-0.25 * z * z)
    # The correction terms can matter even if a single term is below
    # one subnormal step. Scale the entire integral and denominator
    # together, leaving a single final division into that range.
    var gain = Float64(1)
    var even: Float64
    if z >= 37.5:
        gain = bitcast[.float64](UInt64(1535) << 52)
        even = _normal_extreme(z, gain)
    else:
        even = _normal_small(z)
    var density = (scale * gain * decay) * decay
    var t = z / root
    var power = t
    var sign = Float64(-1 if diff < 0 else 1)
    var odd = density
    var area = _Compensated()
    area.add(even)
    area.add(sign * c[1] * odd)
    var whole = Float64(1)
    var normalization = _Compensated()
    normalization.add(whole)
    # Integrate successive Gaussian moments by parts. On the lower
    # half-line only odd powers change sign. The full integral uses
    # just even powers and provides the point-mass normalization.
    for j in range(2, _POISSON_ORDER + 1):
        var ratio = Float64(j - 1) / count
        if j % 2 == 0:
            even = power * density + ratio * even
            area.add(c[j] * even)
            whole *= ratio
            normalization.add(c[j] * whole)
        else:
            odd = power * density + ratio * odd
            area.add(sign * c[j] * odd)
        power *= t
    var norm = normalization.value() * gain
    var tail = area.value() / norm
    var mass = density / norm
    if diff < 0:
        return 1 - tail, tail, mass
    return tail, 1 - tail, mass


struct PoissonDistribution(ImplicitlyCopyable):
    """Poisson law for any finite nonnegative rate and Int threshold.

    Construction and copies take O(1). Read-only queries use constant
    space. Below count 65536, at most 262144 recurrence steps. Above
    that, fixed degree 48 integration in normal coordinates. Tiny masses
    and tails can round to zero, independently of the opposite tail.
    """

    var _rate: Float64

    def __init__(out self, rate: Float64) raises DistributionError:
        """Reject negative and nonfinite rates. Zero denotes a point at zero."""
        if not isfinite(rate) or rate < 0:
            raise DistributionError.invalid_rate
        self._rate = rate

    def _evaluate(self, k: Int) -> Tuple[Float64, Float64, Float64]:
        if k < 0:
            return 0, 1, 0
        if self._rate == 0:
            return 1, 0, Float64(k == 0)
        if k < 65536:
            return _small_poisson(self._rate, k)
        return _large_poisson(self._rate, k)

    def pmf(self, k: Int) -> Float64:
        """Return P(X = k), zero for k < 0 or on underflow."""
        return self._evaluate(k)[2]

    def tails(self, k: Int) -> Tuple[Float64, Float64]:
        """Return P(X <= k) and P(X > k), or (0,1) for negative k."""
        var (p, q, _) = self._evaluate(k)
        return p, q

    def cdf(self, k: Int) -> Float64:
        """Return P(X <= k), zero for k < 0 or on underflow."""
        return self._evaluate(k)[0]

    def survival(self, k: Int) -> Float64:
        """Return P(X > k), one for k < 0 and zero on upper underflow."""
        return self._evaluate(k)[1]


def _empirical_index(size: Int, p: Float64) -> Int:
    # First i with rounded (i+1)/size >= p, size > 0. For sizes
    # up to 2**52, r-1 and r bracket the result. See the proof in
    # docs/distributions.md. Multiplication alone can cross a step.
    var n = Float64(size)
    if size <= 1 << 52:
        var r = Int(p * n)
        return r - Int(r > 0 and Float64(r) / n >= p)
    # Keep the first qualifying index even if multiple adjacent ranks
    # collapse to the same rounded quotient.
    var lo = 0
    var hi = size - 1
    while lo < hi:
        var mid = lo + (hi - lo) // 2
        if Float64(mid + 1) / n < p:
            lo = mid + 1
        else:
            hi = mid
    return lo


struct EmpiricalCDF(Copyable, Movable, Sized):
    """Owned sorted snapshot, with duplicates retained and zeros canonicalized.

    O(n log(n+1)) worst-case preparation, n stored Float64 values and O(n)
    temporary storage. Copies take O(n) time and space. All queries borrow
    without mutation or escaping references and use O(1) scratch.
    """

    var _values: List[Float64]

    def __init__(
        out self, sample: ImmSpan[Float64, _]
    ) raises DistributionError:
        """Copy a nonempty finite sample. Leave the input unchanged on error."""
        if not len(sample):
            raise DistributionError.empty_sample
        var data = List[Float64](capacity=len(sample))
        for x in sample:
            if not isfinite(x):
                raise DistributionError.nonfinite_argument
            data.append(0 if x == 0 else x)
        sort[stable=True](data)
        self._values = data^

    def __len__(self) -> Int:
        """Return the sample size, including multiplicities, in O(1)."""
        return len(self._values)

    def rank(self, x: Float64) raises DistributionError -> Int:
        """Count samples <= finite x, in O(log(n+1)). Can be zero."""
        if not isfinite(x):
            raise DistributionError.nonfinite_argument
        return upper_bound(Span(self._values), x)

    def cdf(self, x: Float64) raises DistributionError -> Float64:
        """Return P(X <= x) for finite x in O(log(n+1))."""
        return Float64(self.rank(x)) / Float64(len(self))

    def survival(self, x: Float64) raises DistributionError -> Float64:
        """Return P(X > x) for finite x in O(log(n+1))."""
        return Float64(len(self) - self.rank(x)) / Float64(len(self))

    def at_rank(self, rank: Int) raises DistributionError -> Float64:
        """Return the order statistic at a one-based rank in 1...n, in O(1)."""
        if rank <= 0 or rank > len(self):
            raise DistributionError.invalid_rank
        return self._values[rank - 1]

    def quantile(self, p: Float64) raises DistributionError -> Float64:
        """Return the least observation whose reported CDF reaches p.

        Accept finite p in [0,1], with zero selecting the minimum. Compare
        the same rounded quotients as cdf. O(1) through 2**52 samples,
        O(log(n+1)) worst case.
        """
        if not isfinite(p) or p < 0 or p > 1:
            raise DistributionError.invalid_probability
        return self._values[_empirical_index(len(self), p)]
