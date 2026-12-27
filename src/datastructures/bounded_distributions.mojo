"""Continuous probability laws supported on a finite interval."""

from std.math import abs, atan2, inf, isfinite, log, log1p, pi, sin, sqrt
from .continuous_distribution import (
    ContinuousDistribution,
    DistributionError,
    _check_shape,
)
from .incomplete_beta import _Beta, _offset, _power
from ._probability import _Shape, _inverse
from ._special import _wide_exp


struct _Interval(ImplicitlyCopyable):
    var lo: Float64
    var hi: Float64
    var scale: Float64
    var width: Float64

    def __init__(out self, lo: Float64, hi: Float64) raises DistributionError:
        if not isfinite(lo) or not isfinite(hi) or lo >= hi:
            raise DistributionError.invalid_bounds
        self.lo = lo
        self.hi = hi
        # Keep small intervals intact. Only opposite signs can overflow.
        self.scale = 1 if isfinite(hi - lo) else 0.5
        self.width = hi * self.scale - lo * self.scale

    def clamp[w: Int](self, x: SIMD[.float64, w]) -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        return min(max(x, V(self.lo)), V(self.hi))

    def apply[
        w: Int
    ](
        self,
        right: SIMD[.bool, w],
        factor: SIMD[.float64, w],
        distance: SIMD[.float64, w],
    ) -> SIMD[.float64, w]:
        # distance is in scaled coordinates. Fuse the final operation
        # when the displacement itself could overflow.
        comptime V = SIMD[.float64, w]
        var endpoint = right.select(V(self.hi), V(self.lo))
        var k = right.select(-factor, factor) / self.scale
        return self.clamp[w](k.fma(distance, endpoint))


def _near_endpoint[
    w: Int, upper: Bool
](p: SIMD[.float64, w]) -> Tuple[SIMD[.bool, w], SIMD[.float64, w]]:
    var q = 1 - p
    var right = p.lt(q) if upper else p.gt(q)
    return right, min(p, q)


struct UniformDistribution(ContinuousDistribution, ImplicitlyCopyable):
    """Constant density on a closed interval, zero elsewhere.

    Own finite bounds. Construct, copy and query in O(1) time and space.
    Both endpoints have the same density as the interior.
    """

    var _range: _Interval

    def __init__(
        out self, lower: Float64 = 0, upper: Float64 = 1
    ) raises DistributionError:
        """Require finite lower < upper. Default to the unit interval."""
        self._range = _Interval(lower, upper)

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        ref r = self._range
        var live = x.ge(r.lo) & x.le(r.hi)
        return live.select(V(r.scale / r.width), V(0))

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        ref r = self._range
        var z = r.clamp[w](x) * r.scale
        return (z - r.lo * r.scale) / r.width, (r.hi * r.scale - z) / r.width

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        var (right, small) = _near_endpoint[w, upper](p)
        return self._range.apply[w](
            right, small, SIMD[.float64, w](self._range.width)
        )


struct TriangularDistribution(ContinuousDistribution, ImplicitlyCopyable):
    """Piecewise linear density on a closed interval.

    Own the finite endpoints and mode. Either endpoint can be the mode
    and then has the full peak density. Construct, copy and query in
    O(1) time and space.
    """

    var _range: _Interval
    var _mode: Float64
    var _left: Float64
    var _right: Float64
    var _left_root: Float64
    var _right_root: Float64

    def __init__(
        out self, lower: Float64 = -1, mode: Float64 = 0, upper: Float64 = 1
    ) raises DistributionError:
        """Require lower < upper, then lower <= mode <= upper, all finite."""
        self._range = _Interval(lower, upper)
        if not isfinite(mode) or mode < lower or mode > upper:
            raise DistributionError.invalid_mode
        self._mode = mode
        var scale = self._range.scale
        self._left = mode * scale - lower * scale
        self._right = upper * scale - mode * scale
        # A normalized side can be subnormal even when the requested
        # quantile is ordinary. Scale the roots before multiplying.
        var root = sqrt(self._range.width)
        self._left_root = sqrt(self._left) * root
        self._right_root = sqrt(self._right) * root

    def _side[
        w: Int
    ](self, x: SIMD[.float64, w]) -> Tuple[
        SIMD[.bool, w], SIMD[.float64, w], SIMD[.float64, w], SIMD[.float64, w]
    ]:
        comptime V = SIMD[.float64, w]
        ref r = self._range
        var z = r.clamp[w](x)
        # At the mode use the longer side, including endpoint modes.
        var left = z.le(self._mode) if self._left >= self._right else z.lt(
            self._mode
        )
        z *= r.scale
        var span = left.select(V(self._left), V(self._right))
        var a = z - r.lo * r.scale
        var b = r.hi * r.scale - z
        return left, left.select(a, b), left.select(b, a), span

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        ref r = self._range
        var (_, d, _, side) = self._side[w](x)
        var v = (d / side) * (2 * r.scale) / r.width
        return (x.ge(r.lo) & x.le(r.hi)).select(v, 0)

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        comptime V = SIMD[.float64, w]
        ref r = self._range
        var (left, d, other, side) = self._side[w](x)
        var h = d / side
        var small = (d / r.width) * h
        # For an endpoint mode, 1-CDF may round away the entire tail.
        # Integrate the remaining trapezoid and the opposite triangle.
        var mid = abs(r.clamp[w](x) * r.scale - self._mode * r.scale)
        var rest = min(V(1), other / r.width + (mid / r.width) * h)
        return left.select(small, rest), left.select(rest, small)

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        ref r = self._range
        var low = 1 - p if upper else p
        var high = p if upper else 1 - p
        var left = (low.le(0.5) & low.le(self._left / r.width)) | (
            low.gt(0.5) & high.ge(self._right / r.width)
        )
        var mass = left.select(low, high)
        var side = left.select(V(self._left), V(self._right))
        var other = left.select(V(self._right), V(self._left))
        var root = sqrt(mass)
        var far = mass.gt(0.5)
        var d = left.select(V(self._left_root), V(self._right_root))
        if far.reduce_or():
            # Rationalize width - sqrt(mass*side*width) from the
            # opposite end. Keep the directly supplied small probability.
            var rev = left.select(high, low)
            var denom = root.fma(d / r.width, V(1))
            var half = other / denom
            var back = rev.fma(side / denom, half)
            d = far.select(back, d)
        var y = r.apply[w](far ^ ~left, far.select(V(1), root), d)
        # When the mode probability is supplied exactly, avoid making
        # two rounded square roots stand in for the known answer.
        var at_mode = (low.le(0.5) & low.eq(self._left / r.width)) | (
            low.gt(0.5) & high.eq(self._right / r.width)
        )
        y = (at_mode & min(low, high).gt(1e-300)).select(V(self._mode), y)
        var a = V(r.hi if upper else r.lo)
        var b = V(r.lo if upper else r.hi)
        return p.eq(0).select(a, p.eq(1).select(b, y))


def _sqrt_distance[
    w: Int
](a: SIMD[.float64, w], b: SIMD[.float64, w]) -> SIMD[.float64, w]:
    var d = a - b
    var near = isfinite(d)
    if near.reduce_and():
        return sqrt(d)
    return near.select(
        sqrt(d), sqrt(a * 0.5 - b * 0.5) * Float64(1.41421356237309504880)
    )


struct ArcsineDistribution(ContinuousDistribution, ImplicitlyCopyable):
    """Arcsine law on a finite interval, with infinite endpoint density.

    Own finite bounds. Construct, copy and query in O(1) time and space.
    """

    var _range: _Interval

    def __init__(
        out self, lower: Float64 = 0, upper: Float64 = 1
    ) raises DistributionError:
        """Require finite lower < upper. Default to the unit interval."""
        self._range = _Interval(lower, upper)

    def _roots[
        w: Int
    ](self, x: SIMD[.float64, w]) -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        comptime V = SIMD[.float64, w]
        ref r = self._range
        var z = r.clamp[w](x)
        return _sqrt_distance[w](z, V(r.lo)), _sqrt_distance[w](V(r.hi), z)

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        ref r = self._range
        var (a, b) = self._roots[w](x)
        var y = Float64(1 / pi) / a / b
        return (x.ge(r.lo) & x.le(r.hi)).select(y, 0)

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        var (a, b) = self._roots[w](x)
        var t = atan2(min(a, b), max(a, b)) * Float64(2 / pi)
        var left = a.le(b)
        return left.select(t, 1 - t), left.select(1 - t, t)

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        ref r = self._range
        var (right, small) = _near_endpoint[w, upper](p)
        var s = sin(small * Float64(pi / 2))
        var y = r.apply[w](right, s, s * r.width)
        var middle = (Float64(0.5) / r.scale).fma(r.width, r.lo)
        return p.eq(0.5).select(V(middle), y)


def _beta_edge(a: Float64, b: Float64) -> Float64:
    if a < 1:
        return inf[.float64]()
    return b if a == 1 else 0


struct BetaDistribution(ContinuousDistribution, ImplicitlyCopyable):
    """Beta density on [0,1] with one-sided endpoint limits.

    Own two finite positive shapes and a cached normalizer. Construct,
    copy and evaluate density in O(1). Use the bounded incomplete beta
    and inverse iterations for probabilities and quantiles. Report
    convergence_failure if those kernels cannot resolve a result.
    """

    var _a: Float64
    var _b: Float64
    var _prepared: _Shape[1]

    def __init__(
        out self, alpha: Float64 = 1, beta: Float64 = 1
    ) raises DistributionError:
        """Require two finite positive shapes. Default to uniform."""
        _check_shape(alpha)
        _check_shape(beta)
        self._a = alpha
        self._b = beta
        self._prepared = _Beta.prepare[1](alpha, beta)

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        var a = V(self._a)
        var b = V(self._b)
        var inside = x.gt(0) & x.lt(1)
        var z = inside.select(x, V(0.5))
        var y = 1 - z
        var d = _offset[w](a, b, z, y)
        var lp = _power[w](a, b, z, y, d, V(self._prepared.scale))
        var f = _wide_exp[w](lp - log(z) - log1p(-z))
        var left = V(_beta_edge(self._a, self._b))
        var right = V(_beta_edge(self._b, self._a))
        return inside.select(
            f, x.eq(0).select(left, x.eq(1).select(right, V(0)))
        )

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        comptime V = SIMD[.float64, w]
        var z = min(V(1), max(x, V(0)))
        ref t = self._prepared
        var prepared = _Shape[w](V(t.scale), V(t.left), V(t.right))
        try:
            return _Beta.evaluate[w](
                V(self._a), V(self._b), z, 0, prepared
            ).values()
        except:
            raise DistributionError.convergence_failure

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        try:
            return _inverse[_Beta, w, upper](V(self._a), V(self._b), p, 0)
        except:
            raise DistributionError.convergence_failure
