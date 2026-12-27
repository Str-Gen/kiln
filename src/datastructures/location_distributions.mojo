"""Symmetric continuous laws on the full real line."""

from std.math import abs, atan2, isfinite, log, log1p, pi, tan
from ._special import _wide_exp
from .continuous_distribution import (
    ContinuousDistribution,
    DistributionError,
    _check_scale,
)
from .distributions import _standardize


struct _Location(ImplicitlyCopyable):
    var at: Float64
    var scale: Float64

    def __init__(
        out self, location: Float64, scale: Float64
    ) raises DistributionError:
        if not isfinite(location):
            raise DistributionError.invalid_location
        _check_scale(scale)
        self.at = location
        self.scale = scale

    def apply[w: Int](self, z: SIMD[.float64, w]) -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        return z.fma(V(self.scale), V(self.at))

    def standard[w: Int](self, x: SIMD[.float64, w]) -> SIMD[.float64, w]:
        return _standardize(x, self.at, self.scale)


def _symmetric[
    w: Int
](z: SIMD[.float64, w], small: SIMD[.float64, w]) -> Tuple[
    SIMD[.float64, w], SIMD[.float64, w]
]:
    var below = z.lt(0)
    return below.select(small, 1 - small), below.select(1 - small, small)


def _side[
    w: Int, upper: Bool
](p: SIMD[.float64, w]) -> Tuple[SIMD[.bool, w], SIMD[.float64, w]]:
    var negative = p.gt(0.5) if upper else p.lt(0.5)
    return negative, min(p, 1 - p)


struct LogisticDistribution(ContinuousDistribution, ImplicitlyCopyable):
    """Logistic law with location and scale, supported on the real line.

    Own both parameters. Copy and query in O(1) time and space.
    Return signed infinities at the quantile endpoints.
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
        var h = abs(self._place.standard[w](x))
        var t = _wide_exp[w](-h)
        var v = 1 + t
        var f = t / (v * v) / self._place.scale
        if h.gt(700).reduce_or():
            f = h.gt(700).select(_wide_exp[w](-h - log(self._place.scale)), f)
        return f

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        var z = self._place.standard[w](x)
        var t = _wide_exp[w](-abs(z))
        return _symmetric[w](z, t / (1 + t))

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        var (negative, t) = _side[w, upper](p)
        var z = log1p(-t) - log(t)
        if t.gt(0.25).reduce_or():
            z = t.gt(0.25).select(log1p((1 - 2 * t) / t), z)
        return self._place.apply[w](negative.select(-z, z))


struct LaplaceDistribution(ContinuousDistribution, ImplicitlyCopyable):
    """Double-exponential law with median location and positive scale.

    Own two parameters. Copy and query in O(1) time and space.
    Both quantile endpoints are signed infinities.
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
        var h = abs(self._place.standard[w](x))
        var density = 0.5 * _wide_exp[w](-h) / self._place.scale
        if h.gt(700).reduce_or():
            density = h.gt(700).select(
                _wide_exp[w](
                    -h
                    - log(self._place.scale)
                    - Float64(0.69314718055994530942)
                ),
                density,
            )
        return density

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        var z = self._place.standard[w](x)
        return _symmetric[w](z, 0.5 * _wide_exp[w](-abs(z)))

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        var (negative, t) = _side[w, upper](p)
        var z = log(2 * t)
        return self._place.apply[w](negative.select(z, -z))


struct CauchyDistribution(ContinuousDistribution, ImplicitlyCopyable):
    """Cauchy location and scale law on the full real line.

    Own the two finite parameters. Copy and query in O(1) time and
    space. Return signed infinities at the quantile endpoints.
    """

    var _place: _Location

    def __init__(
        out self, location: Float64 = 0, scale: Float64 = 1
    ) raises DistributionError:
        """Check finite location, then positive finite scale."""
        self._place = _Location(location, scale)

    def _scaled[
        w: Int
    ](self, x: SIMD[.float64, w]) -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w], SIMD[.float64, w]
    ]:
        comptime V = SIMD[.float64, w]
        var d = x - self._place.at
        var s = V(self._place.scale)
        var t = V(1)
        var ok = isfinite(d)
        if not ok.reduce_and():
            d = ok.select(d, x * 0.5 - self._place.at * 0.5)
            t = ok.select(t, V(0.5))
            s *= t
        return d, s, t

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        var (d, s, t) = self._scaled[w](x)
        var h = max(abs(d), s)
        var r = min(abs(d), s) / h
        var factor = Float64(1 / pi) * t / r.fma(r, V(1))
        var ratio = s / h
        var f = ratio * factor / h
        # The first division may only have a few significant bits when
        # the scale is subnormal. Here h*h is always representable.
        var tiny = ratio.lt(1e-296) & h.lt(1)
        if tiny.reduce_or():
            f = tiny.select((s / (h * h)) * factor, f)
        return f

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        var (d, s, _) = self._scaled[w](x)
        var small = atan2(s, abs(d)) * Float64(1 / pi)
        return _symmetric[w](d, small)

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        var (negative, t) = _side[w, upper](p)
        var interior = t.gt(0.25)
        var v = tan(interior.select(0.5 - t, t) * Float64(pi))
        var z = interior.select(v, V(1) / v)
        # Keep the two quartiles exact even on targets with inexact tan(pi/4).
        z = t.eq(0.25).select(V(1), z)
        var x = self._place.apply[w](negative.select(-z, z))
        var tiny = t.lt(1e-300)
        if tiny.reduce_or():
            # tan(pi*t) agrees with pi*t here. Divide scale by t
            # before applying pi if both operands could be subnormal.
            var half = (V(self._place.scale) * Float64(0.5 / pi)) / t
            var raw = V(self._place.scale) / t
            half = isfinite(raw).select(raw * Float64(0.5 / pi), half)
            var sign = negative.select(V(-2), V(2))
            x = (tiny & t.gt(0)).select(sign.fma(half, V(self._place.at)), x)
        return x
