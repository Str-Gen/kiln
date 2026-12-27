"""Heavy tails, Gaussian radii and maxima. See docs/extreme-distributions.md."""

from std.math import abs, expm1, inf, isfinite, log, log1p, sqrt
from ._compensated import _compensated_add
from ._special import _wide_exp
from .continuous_distribution import (
    ContinuousDistribution,
    DistributionError,
    _check_scale,
    _check_shape,
)
from .location_distributions import _Location
from .positive_distributions import (
    _hazard_at,
    _hazard_tails,
    _log_ratio,
    _scaled_exp,
)


struct ParetoDistribution(ContinuousDistribution, ImplicitlyCopyable):
    """Power law above a positive minimum. Own both parameters.

    The minimum is the scale. Density there is shape/scale.
    Scalar calls take O(1) time and space. Upper support is unbounded.
    """

    var _scale: Float64
    var _shape: Float64
    var _log_shape: Float64

    def __init__(
        out self, scale: Float64 = 1, shape: Float64 = 1
    ) raises DistributionError:
        """Check finite positive scale, then finite positive shape."""
        _check_scale(scale)
        _check_shape(shape)
        self._scale = scale
        self._shape = shape
        self._log_shape = log(shape)

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        var s = V(self._scale)
        var v = max(x, s)
        var h = self._shape * _log_ratio[w](v, self._scale)
        var y = _wide_exp[w](self._log_shape - log(v) - h)
        return x.gt(s).select(
            y, x.eq(s).select(V(self._shape / self._scale), V(0))
        )

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        var v = max(x, SIMD[.float64, w](self._scale))
        return _hazard_tails[w](self._shape * _log_ratio[w](v, self._scale))

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        return _scaled_exp[w](
            _hazard_at[w, upper](p) / self._shape, self._scale
        )


struct RayleighDistribution(ContinuousDistribution, ImplicitlyCopyable):
    """Radius of two independent centered normals with common scale.

    Own the scale. Scalar calls use constant time and space.
    Support is nonnegative with zero density at the origin.
    """

    var _scale: Float64
    var _log_scale: Float64

    def __init__(out self, scale: Float64 = 1) raises DistributionError:
        """Require a finite, positive standard deviation."""
        _check_scale(scale)
        self._scale = scale
        self._log_scale = log(scale)

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        var z = x / self._scale
        var live = z.gt(0) & isfinite(z)
        z = live.select(z, V(1))
        var d = _wide_exp[w](log(z) - self._log_scale - (z * 0.5) * z)
        return live.select(d, V(0))

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        var z = max(x, SIMD[.float64, w](0)) / self._scale
        return _hazard_tails[w]((z * 0.5) * z)

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        return self._scale * sqrt(2 * _hazard_at[w, upper](p))


def _maximum_pdf[
    w: Int
](u: SIMD[.float64, w], scale: Float64, shape: Float64) -> SIMD[.float64, w]:
    # u is the Gumbel variate. Combining the powers before expanding
    # preserves densities rescued from underflow by a narrow scale.
    var t = _wide_exp[w](-u)
    var d = _wide_exp[w](-(1 + shape) * u - t - log(scale))
    return isfinite(t).select(d, 0)


def _maximum_tails[
    w: Int
](u: SIMD[.float64, w]) -> Tuple[SIMD[.float64, w], SIMD[.float64, w]]:
    var (high, low) = _hazard_tails[w](_wide_exp[w](-u))
    return low, high


struct ExtremeValueDistribution(ContinuousDistribution, ImplicitlyCopyable):
    """Gumbel law for maxima on the whole real line.

    Own the location and scale. Quantile limits are -inf and +inf.
    Scalar queries take O(1) time and space.
    """

    var _place: _Location

    def __init__(
        out self, location: Float64 = 0, scale: Float64 = 1
    ) raises DistributionError:
        """Check finite location, then positive finite scale."""
        self._place = _Location(location, scale)

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        return _maximum_pdf[w](self._place.standard[w](x), self._place.scale, 0)

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        return _maximum_tails[w](self._place.standard[w](x))

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        return self._place.apply[w](-log(_hazard_at[w, not upper](p)))


struct GeneralizedExtremeValueDistribution(
    ContinuousDistribution, ImplicitlyCopyable
):
    """Maximum law with signed shape xi and owned location and scale.

    Positive xi gives a lower limit and negative xi an upper limit at
    location - scale/xi. At zero this is the Gumbel law.
    Scalar queries take O(1) time and space.
    """

    var _place: _Location
    var _shape: Float64
    var _limit: Float64

    def __init__(
        out self, location: Float64 = 0, scale: Float64 = 1, shape: Float64 = 0
    ) raises DistributionError:
        """Check finite location, positive finite scale and finite shape."""
        self._place = _Location(location, scale)
        if not isfinite(shape):
            raise DistributionError.invalid_shape
        self._shape = shape
        self._limit = location - scale / shape if shape != 0 else 0

    def _transform[w: Int](self, x: SIMD[.float64, w]) -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        var z = self._place.standard[w](x)
        var a = self._shape
        if a == 0:
            return z
        var live = x.gt(self._limit) if a > 0 else x.lt(self._limit)
        var s = live.select(z * a, V(0))
        var b = log1p(max(s, V(-1)))
        # Near the support limit the last addition can erase the
        # remaining distance. Retain the subtraction residual too.
        var near = live & s.lt(-0.5)
        if near.reduce_or():
            var (dx, e) = _compensated_add[w](x, V(0), V(-self._place.at))
            var r = e.fma(V(a), dx.fma(V(a), V(self._place.scale)))
            var base = isfinite(dx).select(
                r / self._place.scale, z.fma(V(a), V(1))
            )
            b = near.select(log(max(base, V(0))), b)
        var large = s.gt(Float64.max_finite)
        if large.reduce_or():
            var dx = x - self._place.at
            var mag = isfinite(dx).select(
                abs(dx), abs(x * 0.5 - 0.5 * self._place.at)
            )
            var lh = log(mag) + log(abs(a)) - log(self._place.scale)
            b = large.select(isfinite(dx).select(lh, lh + log(Float64(2))), b)
        # For subnormal a*z the multiplication can lose every bit.
        var u = abs(s).lt(1e-16).select(z, b / a)
        var end = inf[.float64]()
        return live.select(u, V(-end if a > 0 else end))

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        var u = self._transform[w](x)
        var a = self._shape
        var y = _maximum_pdf[w](u, self._place.scale, a)
        if a <= -1:
            var at = 1 / self._place.scale if a == -1 else inf[.float64]()
            y = x.ge(self._limit).select(
                x.eq(self._limit).select(V(at), V(0)), y
            )
        return y

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        return _maximum_tails[w](self._transform[w](x))

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        var u = -log(_hazard_at[w, not upper](p))
        var a = self._shape
        if a == 0:
            return self._place.apply[w](u)
        var t = a * u
        var z = abs(t).lt(1e-16).select(u, expm1(t) / a)
        var value = self._place.apply[w](z)
        # A standardized quantile may overflow only to be multiplied
        # by a small scale. Fold it into the logarithm in those lanes.
        var large = t.gt(700) | (~isfinite(z) & t.gt(0))
        if large.reduce_or():
            var v = _wide_exp[w](t + log(self._place.scale) - log(abs(a)))
            value = large.select(self._place.at + (v if a > 0 else -v), value)
        var end = V(self._limit)
        var close = t.lt(-1)
        if close.reduce_or() and isfinite(self._limit):
            # Keep the small distance to the finite endpoint even
            # when expm1 has already rounded to -1.
            var ratio = self._place.scale / a
            var delta = _scaled_exp[w](t, abs(ratio))
            value = close.select(end + (delta if a > 0 else -delta), value)
        value = max(value, end) if a > 0 else min(value, end)
        return t.eq(-inf[.float64]()).select(end, value)
