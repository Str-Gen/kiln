"""Checked continuous laws with positive support."""

from std.math import expm1, inf, isfinite, log, log1p
from ._special import _wide_exp
from .continuous_distribution import (
    ContinuousDistribution,
    DistributionError,
    _check_scale,
    _check_shape,
)
from .distributions import _gaussian_quantile, _gaussian_tails, _standardize
from ._gamma_density import _gamma_normalizer, _gamma_one, _scaled_gamma_power
from ._probability import _inverse, _Shape
from .incomplete_gamma import _Gamma


def _hazard_tails[
    w: Int
](h: SIMD[.float64, w]) -> Tuple[SIMD[.float64, w], SIMD[.float64, w]]:
    # Avoid cancellation at zero and keep a direct upper tail at infinity.
    var q = _wide_exp[w](-h)
    var p = 1 - q
    var small = h.lt(0.5)
    if small.reduce_or():
        p = small.select(-expm1(-h), p)
    return p, q


def _hazard_at[w: Int, upper: Bool](p: SIMD[.float64, w]) -> SIMD[.float64, w]:
    comptime if upper:
        return -log(p)
    else:
        return -log1p(-p)


struct ExponentialDistribution(ContinuousDistribution, ImplicitlyCopyable):
    """Positive rate law on [0,+infinity), with density rate at zero.

    Own one checked finite rate. Copy and query in O(1) time and space.
    Return zero density below support and quantile limits zero and +inf.
    """

    var _rate: Float64

    def __init__(out self, rate: Float64 = 1) raises DistributionError:
        """Require a positive finite rate. The default has mean one."""
        if not isfinite(rate) or rate <= 0:
            raise DistributionError.invalid_rate
        self._rate = rate

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        var h = max(x, V(0)) * self._rate
        var normal = _wide_exp[w](-h) * self._rate
        var far = h.gt(700)
        if far.reduce_or():
            normal = far.select(_wide_exp[w](V(log(self._rate)) - h), normal)
        return x.ge(0).select(normal, 0)

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        return _hazard_tails[w](max(x, SIMD[.float64, w](0)) * self._rate)

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        return _hazard_at[w, upper](p) / self._rate


def _at_zero(shape: Float64, scale: Float64) -> Float64:
    if shape == 1:
        return 1 / scale
    return inf[.float64]() if shape < 1 else 0


def _log_ratio[w: Int](x: SIMD[.float64, w], b: Float64) -> SIMD[.float64, w]:
    # x, b are positive. Recover ratios near one before division rounds
    # away the displacement. Outside normal range, divide in log space.
    comptime V = SIMD[.float64, w]
    var ratio = x / b
    var y = log(ratio)
    var close = abs(ratio - 1).lt(0.25)
    if close.reduce_or():
        y = close.select(log1p((x - b) / b), y)
    var far = ratio.lt(1e-300) | ~isfinite(ratio)
    if far.reduce_or():
        y = far.select(log(x) - log(b), y)
    return y


def _scaled_exp[w: Int](t: SIMD[.float64, w], b: Float64) -> SIMD[.float64, w]:
    # Multiplication by b can bring even an overflowing exponential
    # back into range, or rescue bits lost in a subnormal.
    var outside = abs(t).gt(700)
    if outside.reduce_or():
        return _wide_exp[w](outside.select(t + log(b), t)) * outside.select(
            SIMD[.float64, w](1), b
        )
    return _wide_exp[w](t) * b


struct GammaDistribution(ContinuousDistribution, ImplicitlyCopyable):
    """Gamma law with finite positive shape and scale, both owned.

    The support limits are zero and positive infinity. Return zero
    density for negative x and the right limit at zero. Copy in O(1).
    Use bounded scratch. A tail uses up to 4096 terms and an inverse
    uses at most 512 such evaluations. See gamma_tails and gamma_p_inv.
    """

    var _a: Float64
    var _b: Float64
    var _normalizer: Float64
    var _log_gamma_one: Float64

    def __init__(
        out self, shape: Float64, scale: Float64 = 1
    ) raises DistributionError:
        """Check shape then scale and cache two constants in bounded time."""
        _check_shape(shape)
        _check_scale(scale)
        self._a = shape
        self._b = scale
        self._normalizer = _gamma_normalizer[1](shape)
        self._log_gamma_one = _gamma_one[1](shape) if shape <= 1 else (
            log(shape) - self._normalizer if shape <= 2 else 0
        )

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        # The gamma power already includes the factor x, which folds
        # the scale correction into the final division by the original x.
        comptime V = SIMD[.float64, w]
        var z = x.gt(0).select(x, self._b)
        var r = z / self._b
        var normal = isfinite(r) & r.ge(1e-300)
        var value = _scaled_gamma_power[w](
            V(self._a), normal.select(r, 1), V(self._normalizer)
        )
        if not normal.reduce_and():
            var low = V(-inf[.float64]())
            if self._a < 32:
                low = (log(z) - log(self._b)) * self._a + self._normalizer
            value = normal.select(
                value, isfinite(r).select(low, -inf[.float64]())
            )
        var density = _wide_exp[w](value - log(z))
        return x.gt(0).select(
            density, x.eq(0).select(_at_zero(self._a, self._b), 0)
        )

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        comptime V = SIMD[.float64, w]
        var r = max(x, V(0)) / self._b
        var finite = isfinite(r)
        var a = V(self._a)
        var prepared = _Shape[w](
            V(self._normalizer), V(self._log_gamma_one), V(0)
        )
        var p: V
        var q: V
        try:
            var group = _Gamma.evaluate[w](
                a, a, finite.select(r, 0), 0, prepared
            )
            p, q = group.values()
        except:
            raise DistributionError.convergence_failure
        var low = x.gt(0) & r.lt(1e-300)
        if self._a <= 2 and low.reduce_or():
            var t = (
                log(low.select(x, 1)) - log(self._b)
            ) * self._a - self._log_gamma_one
            var (h, l) = _hazard_tails[w](-t)
            p = low.select(l, p)
            q = low.select(h, q)
        return finite.select(p, 1), finite.select(q, 0)

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        var a = V(self._a)
        var y: V
        try:
            y = _inverse[_Gamma, w, upper](a, a, p, 0)
        except:
            raise DistributionError.convergence_failure
        var low = y.lt(1e-300) & p.gt(0) & p.lt(1)
        if self._a <= 2 and low.reduce_or():
            # Near zero P(a,t) = t^a / Gamma(a+1) * (1+O(t)).
            var lp = log1p(-p) if upper else log(p)
            var adjusted = (lp + self._log_gamma_one) / self._a + log(self._b)
            return low.select(_wide_exp[w](adjusted), y * self._b)
        return y * self._b


struct WeibullDistribution(ContinuousDistribution, ImplicitlyCopyable):
    """Weibull law with positive shape and scale. O(1) copy and queries.

    Own the two finite parameters. The quantile limits are zero and
    positive infinity. Return the right-hand density at zero, zero below.
    """

    var _a: Float64
    var _b: Float64

    def __init__(
        out self, shape: Float64, scale: Float64 = 1
    ) raises DistributionError:
        """Check positive shape then positive scale in O(1)."""
        _check_shape(shape)
        _check_scale(scale)
        self._a = shape
        self._b = scale

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        var z = x.gt(0).select(x, self._b)
        var t = _log_ratio[w](z, self._b) * self._a
        var h = _wide_exp[w](t)
        var value = _wide_exp[w](log(self._a) + t - h - log(z))
        value = isfinite(h).select(value, 0)
        return x.gt(0).select(
            value, x.eq(0).select(_at_zero(self._a, self._b), 0)
        )

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        var z = x.gt(0).select(x, self._b)
        var t = _log_ratio[w](z, self._b) * self._a
        return _hazard_tails[w](x.gt(0).select(_wide_exp[w](t), 0))

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        var h = _hazard_at[w, upper](p)
        return _scaled_exp[w](log(h) / self._a, self._b)


struct LognormalDistribution(ContinuousDistribution, ImplicitlyCopyable):
    """Exponentiate a normal variable with the supplied location and scale.

    Own two finite parameters. Density vanishes for x <= 0. Quantile
    limits are zero and positive infinity. O(1) time and space per query.
    """

    var _mu: Float64
    var _sigma: Float64

    def __init__(
        out self, location: Float64 = 0, scale: Float64 = 1
    ) raises DistributionError:
        """Check log-location then positive log-scale in O(1)."""
        if not isfinite(location):
            raise DistributionError.invalid_location
        _check_scale(scale)
        self._mu = location
        self._sigma = scale

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        var lx = log(x.gt(0).select(x, 1))
        var z = _standardize(lx, self._mu, self._sigma)
        var t = (
            (-0.5 * z).fma(z, -lx)
            - log(self._sigma)
            - Float64(0.91893853320467274178)
        )
        return x.gt(0).select(_wide_exp[w](t), 0)

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        var z = _standardize(log(x.gt(0).select(x, 1)), self._mu, self._sigma)
        var (lo, hi) = _gaussian_tails[w](z)
        return x.gt(0).select(lo, 0), x.gt(0).select(hi, 1)

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        return _wide_exp[w](
            _gaussian_quantile[w, upper](p, self._mu, self._sigma)
        )
