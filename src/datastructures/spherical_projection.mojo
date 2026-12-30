"""Unit-sphere maps. See docs/spherical-projections.md."""

from std.collections import ImmSpan
from std.math import abs, asinh, sin
from .spherical_path import SphericalPoint, SphericalError, _Rad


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


struct Mercator(_Forward):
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
        var x = lon - V(self._lon)
        x = x.ge(180).select(x - 360, x.lt(-180).select(x + 360, x))
        var t = sin(lat * V(_Rad)) / sin((90 - abs(lat)) * V(_Rad))
        return x * V(_Rad), asinh(t)
