"""Inverse Gaussian and hyperexponential laws on the positive half-line."""
from std.collections import ImmSpan
from std.math import abs, erf, erfc, exp, inf, isfinite, log, log1p, sqrt
from std.memory import bitcast
from ._probability import _mills
from ._special import _wide_exp
from ._compensated import _LaneTotals, _Compensated
from .positive_distributions import _hazard_tails
from .continuous_distribution import (
    ContinuousDistribution,
    DistributionError,
    _check_scale,
)
from .distributions import _gaussian_quantile


trait _PositiveRoots:
    def _residual[
        w: Int
    ](
        self,
        x: SIMD[.float64, w],
        target: SIMD[.float64, w],
        lower: SIMD[.bool, w],
    ) raises DistributionError -> Tuple[SIMD[.float64, w], SIMD[.float64, w]]:
        # Return F(x)-p or q-S(x), and its nonnegative derivative.
        ...


def _positive_inverse[
    w: Int, upper: Bool
](
    law: Some[_PositiveRoots], p: SIMD[.float64, w], seed: SIMD[.float64, w]
) raises DistributionError -> SIMD[.float64, w]:
    comptime V = SIMD[.float64, w]
    var small = p.le(0.5)
    var lower = ~small if upper else small
    var target = small.select(p, 1 - p)
    var lo = V(0)
    var hi = V(inf[.float64]())
    var x = (seed.gt(0) & isfinite(seed)).select(seed, V(1))
    var result = lower.select(lo, hi)
    var active = target.gt(0)
    if not active.reduce_or():
        return result
    for i in range(75):
        var (residual, pdf) = law._residual[w](x, target, lower)
        var right = residual.lt(0)
        lo = right.select(x, lo)
        hi = right.select(hi, x)
        # Nonnegative binary64 bit patterns preserve order. At most
        # 63 bisections remain after the twelve safeguarded steps.
        var left = bitcast[.uint64, w](lo)
        var gap = bitcast[.uint64, w](hi) - left
        var mid = bitcast[.float64, w](left + (gap >> 1))
        var done = residual.eq(0) | gap.le(1)
        var value = residual.eq(0).select(x, hi)
        if i < 12:
            var step = residual / pdf
            var far = abs(residual).gt(0.5 * target)
            if far.reduce_or():
                var tail = target + lower.select(residual, -residual)
                var jump = (log(tail) - log(target)) * (tail / pdf)
                step = (far & tail.gt(0) & isfinite(jump)).select(
                    lower.select(jump, -jump), step
                )
            var estimate = x - step
            var close = (
                pdf.gt(0) & isfinite(pdf) & abs(step).le(x * 1e-15) & ~far
            )
            done |= close
            value = close.select(x, value)
            var inside = estimate.gt(lo) & estimate.lt(hi)
            mid = inside.select(estimate, mid)
        result = (active & done).select(value, result)
        active &= ~done
        if not active.reduce_or():
            return result
        x = active.select(mid, V(1))
    raise DistributionError.convergence_failure


comptime _INV_SQRT_2 = Float64(0.70710678118654752440)
comptime _SQRT_HALF_PI = Float64(1.25331413731550025121)
comptime _INV_SQRT_TAU = Float64(0.39894228040143267794)
comptime _LOG_SQRT_TAU = Float64(0.91893853320467274178)


def _ratio[w: Int](x: SIMD[.float64, w]) -> SIMD[.float64, w]:
    comptime V = SIMD[.float64, w]
    var far = x.ge(8)
    if far.reduce_and():
        return _mills[w](x)
    var z = far.select(V(0), x)
    var y = _SQRT_HALF_PI * erfc(z * _INV_SQRT_2) * exp(0.5 * z * z)
    if far.reduce_or():
        y = far.select(_mills[w](far.select(x, V(8))), y)
    return y


def _mills_delta(a: Float64, gap: Float64, ma: Float64) -> Float64:
    var b = a + gap
    if a >= 4:
        # Evaluate the divided difference of each continued-fraction
        # tail. Forming a+gap may round to a, but gap is still known.
        var left = Float64(0)
        var right = Float64(0)
        var slope = Float64(0)
        for k in range(44, 0, -1):
            var c = a + left
            var d = b + right
            left = Float64(k) / c
            right = Float64(k) / d
            slope = left * (1 - slope) / d
        return gap * (1 - slope) / ((a + left) * (b + right))
    # Taylor coefficients are moments of exp(-a*t-t^2/2).
    var prev = ma
    var now = 1 - a * ma
    var sum = now
    var scale = Float64(1)
    for k in range(1, 12):
        var following = Float64(k) * prev - a * now
        scale *= (-gap) / Float64(k + 1)
        sum += scale * following
        prev = now
        now = following
    return gap * sum


struct InverseGaussianDistribution(
    ContinuousDistribution, ImplicitlyCopyable, _PositiveRoots
):
    """First passage law with positive mean and scale.

    Own checked parameters. The density vanishes at zero. Request
    either tail directly. Queries use bounded work and constant space.
    """

    var _mu: Float64
    var _root: Float64
    var _log_norm: Float64

    def __init__(
        out self, mean: Float64 = 1, scale: Float64 = 1
    ) raises DistributionError:
        """Check finite positive mean then scale and cache two constants."""
        if mean <= 0 or not isfinite(mean):
            raise DistributionError.invalid_location
        _check_scale(scale)
        self._mu = mean
        self._root = sqrt(scale)
        self._log_norm = 0.5 * log(scale) - _LOG_SQRT_TAU

    def mean(self) -> Float64:
        """Return the distribution mean."""
        return self._mu

    def variance(self) -> Float64:
        """Return mean cubed over scale, possibly positive infinity."""
        var s = (sqrt(self._mu) / self._root) * self._mu
        return s * s

    def _argument[
        w: Int
    ](self, x: SIMD[.float64, w], root: SIMD[.float64, w]) -> SIMD[.float64, w]:
        # Keep the subtraction in the original coordinates near the mean.
        var dx = x - self._mu
        var left = (self._root / root) * (abs(dx) / self._mu)
        var right = (self._root * (dx / root)) / self._mu
        return dx.eq(0).select(
            SIMD[.float64, w](0), dx.lt(0).select(left, right)
        )

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        var y = x.gt(0).select(x, 1)
        var a = self._argument[w](y, sqrt(y))
        var v = _wide_exp[w](self._log_norm - 1.5 * log(y) - (0.5 * a) * a)
        return x.gt(0).select(v, 0)

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        comptime V = SIMD[.float64, w]
        var y = x.gt(0).select(x, 1)
        var root = sqrt(y)
        var a = self._argument[w](y, root)
        var left = y.le(self._mu)
        var live = x.gt(0) & a.lt(40)
        a = live.select(a, V(0))
        var gap = 2 * left.select(
            (self._root * root) / self._mu, self._root / root
        )
        var ma = _ratio[w](a)
        var mb = _ratio[w](a + gap)
        var density = _INV_SQRT_TAU * _wide_exp[w](-0.5 * a * a)
        var p = density * (ma + mb)
        var direct = left & p.le(0.5)
        var difference = ma - mb
        var close = ~direct & live & gap.lt(0.02 * (1 + a))
        if close.reduce_or():
            for i in range(w):
                if close[i]:
                    difference[i] = _mills_delta(a[i], gap[i], ma[i])
        var q = density * difference
        var crossing = left & ~direct
        if crossing.reduce_or():
            q = crossing.select(q + erf(a * _INV_SQRT_2), q)
        var low = direct.select(p, 1 - q)
        var high = direct.select(1 - p, q)
        var below = x.le(self._mu)
        return live.select(low, below.select(V(0), V(1))), live.select(
            high, below.select(V(1), V(0))
        )

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        var k = self._root / sqrt(self._mu)
        var interior = p.gt(0) & p.lt(1)
        var z = _gaussian_quantile[w, upper](interior.select(p, V(0.5)), 0, 1)
        var v = (z - 0.5 / max(k, Float64(0.5))) / (2 * k)
        var q = sqrt(1 + v * v) + abs(v)
        q = v.lt(0).select(V(1) / q, q)
        return _positive_inverse[w, upper](self, p, (self._mu * q) * q)

    def _residual[
        w: Int
    ](
        self,
        x: SIMD[.float64, w],
        target: SIMD[.float64, w],
        lower: SIMD[.bool, w],
    ) raises DistributionError -> Tuple[SIMD[.float64, w], SIMD[.float64, w]]:
        var (a, b) = self.tail_lanes[w](x)
        return lower.select(a - target, target - b), self.density_lanes[w](x)


@fieldwise_init
struct _Phase(ImplicitlyCopyable):
    var rate: Float64
    var probability: Float64
    var coefficient: Float64
    var log_coefficient: Float64
    var log_probability: Float64


def _check_mixture(
    weights: ImmSpan[Float64, _], rates: ImmSpan[Float64, _]
) raises DistributionError -> Tuple[Float64, Int]:
    if not len(weights) or len(weights) != len(rates):
        raise DistributionError.invalid_weights
    var largest = Float64(0)
    var active = 0
    for i in range(len(weights)):
        if not isfinite(weights[i]) or weights[i] < 0:
            raise DistributionError.invalid_weights
        if not isfinite(rates[i]) or rates[i] <= 0:
            raise DistributionError.invalid_rate
        largest = max(largest, weights[i])
        active += Int(weights[i] > 0)
    if largest == 0:
        raise DistributionError.invalid_weights
    return largest, active


struct HyperexponentialDistribution(
    ContinuousDistribution, Copyable, Movable, _PositiveRoots
):
    """Finite positive mixture of exponential waiting times.

    Own active phases in input order. Each query makes O(k) visits for
    k active phases at fixed Float64 precision. Support begins at zero.
    """

    var _phases: List[_Phase]

    def __init__(
        out self, weights: ImmSpan[Float64, _], rates: ImmSpan[Float64, _]
    ) raises DistributionError:
        """Normalize nonnegative weights. Require a positive finite rate in every phase.

        Check equal, nonempty lengths and at least one positive weight.
        Spend O(n) work and store O(k) active phases. Retain no borrow.
        """
        var largest, active = _check_mixture(weights, rates)
        var sum = _Compensated()
        for v in weights:
            sum.add(v / largest)
        var total = sum.value()
        self._phases = List[_Phase](capacity=active)
        for i in range(len(weights)):
            if weights[i] == 0:
                continue
            var p = (weights[i] / largest) / total
            var rate = rates[i]
            var lp = log(p) if p >= 1e-290 else log(weights[i]) - log(
                largest
            ) - log(total)
            var k = lp + log(rate)
            var c = p * rate if p >= 1e-290 else _wide_exp[1](k)
            self._phases.append(_Phase(rate, p, c, k, lp))

    def _moment[squared: Bool](self) -> Float64:
        var sum = _Compensated()
        for phase in self._phases:
            var v = phase.probability / phase.rate
            comptime if squared:
                v /= phase.rate
            if phase.probability < 1e-290:
                var power = 2 if squared else 1
                v = _wide_exp[1](
                    phase.log_probability - Float64(power) * log(phase.rate)
                )
            if not isfinite(v):
                return inf[.float64]()
            sum.add(v)
            if not isfinite(sum.value()):
                return inf[.float64]()
        return sum.value()

    def mean(self) -> Float64:
        """Sum phase means with their probabilities in O(k) work."""
        return self._moment[False]()

    def variance(self) -> Float64:
        """Add within-phase and between-phase variances in O(k) work."""
        var second = self._moment[True]()
        if not isfinite(second):
            return second
        var first = self.mean()
        return second + max(Float64(0), second - first * first)

    def _bounded_density[
        w: Int
    ](self, x: SIMD[.float64, w], total: SIMD[.float64, w]) -> SIMD[
        .float64, w
    ]:
        if isfinite(total).reduce_and():
            return total
        # A convex combination cannot exceed the largest rate. Near
        # Float64.max a rounded partial sum can overflow before its
        # correction is applied. Redo only these lanes at half scale.
        var out = total
        for i in range(w):
            if isfinite(out[i]):
                continue
            var half = _Compensated()
            var maximum = Float64(0)
            for phase in self._phases:
                maximum = max(maximum, phase.rate)
                half.add(
                    (phase.coefficient * 0.5) * _wide_exp[1](-x[i] * phase.rate)
                )
            out[i] = min(maximum, 2 * half.value())
        return out

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        var sum = _LaneTotals[w]()
        var y = max(V(0), x)
        for phase in self._phases:
            var h = y * phase.rate
            var v = _wide_exp[w](-h) * phase.coefficient
            var far = h.gt(700)
            if far.reduce_or():
                v = far.select(_wide_exp[w](phase.log_coefficient - h), v)
            sum.add(v)
        return x.ge(0).select(
            self._bounded_density[w](y, sum.sums + sum.carry), 0
        )

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        comptime V = SIMD[.float64, w]
        var low = _LaneTotals[w]()
        var high = _LaneTotals[w]()
        var y = max(V(0), x)
        for phase in self._phases:
            var (p, q) = _hazard_tails[w](y * phase.rate)
            low.add(phase.probability * p)
            high.add(phase.probability * q)
        var a = low.sums + low.carry
        var b = high.sums + high.carry
        var left = a.le(b)
        return left.select(a, 1 - b), left.select(1 - a, b)

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        var hazard = -log(p) if upper else -log1p(-p)
        var scale = self.mean()
        return _positive_inverse[w, upper](self, p, hazard * scale)

    def _residual[
        w: Int
    ](
        self,
        x: SIMD[.float64, w],
        target: SIMD[.float64, w],
        lower: SIMD[.bool, w],
    ) raises DistributionError -> Tuple[SIMD[.float64, w], SIMD[.float64, w]]:
        # Separate constant terms to distinguish roots on an apparent
        # plateau between very different rates.
        comptime V = SIMD[.float64, w]
        var residual = _LaneTotals[w]()
        residual.add(lower.select(-target, target))
        var density = _LaneTotals[w]()
        for phase in self._phases:
            var h = x * phase.rate
            var (p, q) = _hazard_tails[w](h)
            var high = h.ge(0.5)
            var adjust = ~(lower ^ high)
            var offset = lower.select(
                V(phase.probability), V(-phase.probability)
            )
            residual.add(adjust.select(offset, V(0)))
            residual.add(phase.probability * high.select(-q, p))
            var v = q * phase.coefficient
            var far = h.gt(700)
            if far.reduce_or():
                v = far.select(_wide_exp[w](phase.log_coefficient - h), v)
            density.add(v)
        return residual.sums + residual.carry, self._bounded_density[w](
            x, density.sums + density.carry
        )
