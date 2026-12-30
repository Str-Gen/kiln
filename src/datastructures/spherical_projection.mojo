"""Unit-sphere maps. See docs/spherical-projections.md."""

from std.collections import ImmSpan
from std.math import abs, asinh, sin, sinh, atan, atan2, isfinite, pi
from .spherical_path import (
    SphericalPoint,
    SphericalError,
    _Rad,
    _Origin,
    _norm,
    _latitude_pair,
)


@fieldwise_init
struct ProjectedPoint(ImplicitlyCopyable):
    """East x and north y in sphere radii. O(1) value, checked on inverse."""

    var x: Float64
    var y: Float64


trait _Forward(ImplicitlyCopyable):
    def _forward[
        w: Int
    ](
        self, lon: SIMD[.float64, w], lat: SIMD[.float64, w]
    ) raises SphericalError -> Tuple[SIMD[.float64, w], SIMD[.float64, w]]:
        ...

    def forward(
        self, p: SphericalPoint
    ) raises SphericalError -> ProjectedPoint:
        """Map one point in O(1) time and space. Reject singularities."""
        var (x, y) = self._forward[1](p.longitude(), p.latitude())
        return ProjectedPoint(x, y)

    def forward_many[
        width: Int = 4
    ](self, points: ImmSpan[SphericalPoint, _]) raises SphericalError -> List[
        ProjectedPoint
    ]:
        """Borrow n points, own n results in order. O(n+1) time and space.

        Choose widths 1, 2, 4 or 8. Empty gives empty. On any scalar
        domain error no partial result escapes.
        """
        comptime assert width in (1, 2, 4, 8), "invalid projection width"
        var result = List[ProjectedPoint](capacity=len(points))
        comptime V = SIMD[.float64, width]
        var i = 0
        while len(points) - i >= width:
            var lon = V(0)
            var lat = V(0)
            comptime for j in range(width):
                lon[j] = points[i + j].longitude()
                lat[j] = points[i + j].latitude()
            var (x, y) = self._forward[width](lon, lat)
            comptime for j in range(width):
                result.append(ProjectedPoint(x[j], y[j]))
            i += width
        while i < len(points):
            result.append(self.forward(points[i]))
            i += 1
        return result^


def _wrap[w: Int](lon: SIMD[.float64, w]) -> SIMD[.float64, w]:
    return lon.ge(180).select(lon - 360, lon.lt(-180).select(lon + 360, lon))


trait _Inverse(ImplicitlyCopyable):
    def _inverse[
        w: Int
    ](
        self, x: SIMD[.float64, w], y: SIMD[.float64, w]
    ) raises SphericalError -> Tuple[SIMD[.float64, w], SIMD[.float64, w]]:
        ...

    def inverse(
        self, p: ProjectedPoint
    ) raises SphericalError -> SphericalPoint:
        """Recover one geographic point in O(1). Reject invalid coordinates."""
        if not isfinite(p.x) or not isfinite(p.y):
            raise SphericalError.coordinate
        var (lon, lat) = self._inverse[1](p.x, p.y)
        return SphericalPoint(lon, lat)

    def inverse_many[
        width: Int = 4
    ](self, points: ImmSpan[ProjectedPoint, _]) raises SphericalError -> List[
        SphericalPoint
    ]:
        """Borrow n finite coordinate pairs, own n points. O(n+1) time and space.

        Choose widths 1, 2, 4 or 8. Preserve input order. Empty gives
        empty and a domain error discards all partial results.
        """
        comptime assert width in (1, 2, 4, 8), "invalid projection width"
        var result = List[SphericalPoint](capacity=len(points))
        comptime V = SIMD[.float64, width]
        var i = 0
        while len(points) - i >= width:
            var x = V(0)
            var y = V(0)
            comptime for j in range(width):
                x[j] = points[i + j].x
                y[j] = points[i + j].y
            if not (isfinite(x) & isfinite(y)).reduce_and():
                raise SphericalError.coordinate
            var (lon, lat) = self._inverse[width](x, y)
            comptime for j in range(width):
                result.append(SphericalPoint(lon[j], lat[j]))
            i += width
        while i < len(points):
            result.append(self.inverse(points[i]))
            i += 1
        return result^


struct Mercator(_Forward, _Inverse):
    """Principal cylindrical strip on a sphere. Poles raise coordinate."""

    var _lon: Float64

    def __init__(out self, meridian: Float64 = 0) raises SphericalError:
        """Center at a finite meridian in [-180,180] degrees. O(1)."""
        self._lon = SphericalPoint(meridian, 0).longitude()

    def _forward[
        w: Int
    ](
        self, lon: SIMD[.float64, w], lat: SIMD[.float64, w]
    ) raises SphericalError -> Tuple[SIMD[.float64, w], SIMD[.float64, w]]:
        comptime V = SIMD[.float64, w]
        if abs(lat).eq(90).reduce_or():
            raise SphericalError.coordinate
        var center = V(self._lon)
        var d = lon - center
        var x = _wrap[w](d)
        if abs(d).ge(180).reduce_or():
            # Near a full turn subtract the half turns first. If the
            # difference rounds to the cut, use the TwoSum residual
            # to distinguish the two sides. Exact ties map west.
            var half = d.lt(0).select(V(-180), V(180))
            var residual = (lon - half) - (center + half)
            var t = d - lon
            var err = (lon - (d - t)) + (-center - t)
            x = abs(d).gt(270).select(residual, x)
            x = abs(d).eq(180).select(err.lt(0).select(V(180), V(-180)), x)
        comptime if w > 1:
            var (c, s) = _latitude_pair(lat)
            return x * V(_Rad), asinh(s / c)
        else:
            var t = sin(lat * V(_Rad)) / sin((90 - abs(lat)) * V(_Rad))
            return x * V(_Rad), asinh(t)

    def _inverse[
        w: Int
    ](
        self, x: SIMD[.float64, w], y: SIMD[.float64, w]
    ) raises SphericalError -> Tuple[SIMD[.float64, w], SIMD[.float64, w]]:
        comptime V = SIMD[.float64, w]
        if abs(x).gt(V(Float64(pi))).reduce_or():
            raise SphericalError.coordinate
        var lon = _wrap[w](x / V(_Rad) + V(self._lon))
        # At |y| > 40 the latitude already rounds to the pole.
        var lat = atan(sinh(max(V(-40), min(V(40), y)))) / V(_Rad)
        return lon, min(V(90), max(V(-90), lat))


struct Stereographic(_Forward, _Inverse):
    """Chart tangent at center. An unresolved antipode raises ambiguous."""

    var _center: _Origin

    def __init__(out self, center: SphericalPoint):
        """Own a constant-size frame at center. O(1)."""
        self._center = _Origin(center)

    def _forward[
        w: Int
    ](
        self, lon: SIMD[.float64, w], lat: SIMD[.float64, w]
    ) raises SphericalError -> Tuple[SIMD[.float64, w], SIMD[.float64, w]]:
        comptime V = SIMD[.float64, w]
        var p = self._center.project[w, w > 1](lon, lat)
        var far = p.up.lt(-0.5)
        var scale = 2 / far.select(V(1), 1 + p.up)
        var x = p.east * scale
        var y = p.north * scale
        if far.reduce_or():
            # 1+up loses all significance near the antipode. Cancel
            # with (east²+north²)/(1-up) before projecting each component.
            var r = far.select(_norm[w](p.east, p.north), V(1))
            if r.eq(0).reduce_or():
                raise SphericalError.ambiguous
            var k = 2 * (1 - p.up)
            x = far.select(k * (p.east / r) / r, x)
            y = far.select(k * (p.north / r) / r, y)
            if not (isfinite(x) & isfinite(y)).reduce_and():
                raise SphericalError.overflow
        return x, y

    def _inverse[
        w: Int
    ](
        self, x: SIMD[.float64, w], y: SIMD[.float64, w]
    ) raises SphericalError -> Tuple[SIMD[.float64, w], SIMD[.float64, w]]:
        comptime V = SIMD[.float64, w]
        # Homogeneous form of (4x, 4y, 4-x²-y²). Scale first, even
        # when neither x²+y² nor hypot(x,y) is representable.
        var q = max(V(2), max(abs(x), abs(y)))
        var a = x / q
        var b = y / q
        var c = 2 / q
        var east = 2 * c * a
        var north = 2 * c * b
        var up = c * c - (a * a + b * b)
        var r = V(self._center.c) * up - V(self._center.s) * north
        var z = V(self._center.s) * up + V(self._center.c) * north
        var lon = _wrap[w](V(self._center.lon) + atan2(east, r) / V(_Rad))
        var lat = atan2(z, _norm[w](r, east)) / V(_Rad)
        var zero = x.eq(0) & y.eq(0)
        return zero.select(V(self._center.lon), lon), zero.select(
            V(self._center.lat), min(V(90), max(V(-90), lat))
        )
