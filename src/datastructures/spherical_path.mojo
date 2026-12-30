"""Spherical positions and local tangent planes. See docs/spherical-paths.md."""

from std.collections import ImmSpan
from std.math import abs, atan2, cos, hypot, isfinite, pi, sin

comptime _Rad = Float64(pi) / 180


enum SphericalError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid input, unresolved direction or distance overflow."""

    case coordinate
    case radius
    case overflow
    case ambiguous


def _check_radius(radius: Float64) raises SphericalError:
    if not isfinite(radius) or radius <= 0:
        raise SphericalError.radius


def _scaled(angle: Float64, radius: Float64) raises SphericalError -> Float64:
    _check_radius(radius)
    var d = angle * radius
    if not isfinite(d):
        raise SphericalError.overflow
    return d


def _heading(h: Float64) -> Float64:
    # A tiny westward deviation can round to a full turn.
    comptime turn = 2 * Float64(pi)
    if h < 0:
        var t = h + turn
        return t if t < turn else 0
    return h if h > 0 else 0


@fieldwise_init
struct _Frame[w: Int](ImplicitlyCopyable):
    """Unit vectors resolved on the east, north and outward axes."""

    comptime V = SIMD[DType.float64, Self.w]
    var east: Self.V
    var north: Self.V
    var up: Self.V

    def angle(self) -> Self.V:
        return atan2(hypot(self.east, self.north), self.up)


struct _Origin(ImplicitlyCopyable):
    var lon: Float64
    var lat: Float64
    var s: Float64
    var c: Float64

    def __init__(out self, p: SphericalPoint):
        self.lon = p._lon
        self.lat = p._lat
        self.s = sin(self.lat * _Rad)
        self.c = sin((90 - abs(self.lat)) * _Rad)

    def project[
        w: Int
    ](self, lon: SIMD[DType.float64, w], lat: SIMD[DType.float64, w]) -> _Frame[
        w
    ]:
        comptime V = SIMD[DType.float64, w]
        # Use the closer of the base meridian and its opposite.
        # Subtract 180 from the larger magnitude first to preserve
        # tiny offsets at ±180 degrees and just past the dateline.
        var d = lon - V(self.lon)
        var a = abs(d)
        var turn = d.lt(0).select(V(-180), V(180))
        var half = a.gt(90) & a.le(270)
        var h = (
            abs(lon)
            .ge(90)
            .select((lon - turn) - V(self.lon), lon - (V(self.lon) + turn))
        )
        h = a.gt(270).select(
            (lon - turn) - (V(self.lon) + turn), half.select(h, d)
        )
        var sign = half.select(V(-1), V(1))
        var z = sin(h * V(_Rad / 2))
        var q = 2 * z * z
        var cd = sign * (1 - q)
        var sd = sign * sin(h * V(_Rad))
        var y = sin(lat * V(_Rad))
        var r = sin((90 - abs(lat)) * V(_Rad))
        var offset = lat - sign * V(self.lat)
        # Reorganize the north projection near coincidence and near
        # antipodes. Outside this latitude band use the dot product
        # directly so opposite near-pole latitudes stay resolved.
        var north = (
            abs(offset)
            .le(90)
            .select(
                sin(offset * V(_Rad)) + sign * V(self.s) * r * q,
                V(self.c) * y - V(self.s) * r * cd,
            )
        )
        return _Frame[w](r * sd, north, V(self.s) * y + V(self.c) * r * cd)


struct SphericalPoint(Equatable, ImplicitlyCopyable):
    """Canonical longitude and latitude on a unit sphere, in degrees.

    All scalar operations use O(1) time and space. Values are copied
    independently. All queries borrow and preserve their arguments.
    """

    var _lon: Float64
    var _lat: Float64

    def __init__(out self, lon: Float64, lat: Float64) raises SphericalError:
        """Require finite longitude in [-180,180] and latitude in [-90,90].

        Identify both ends of the dateline and all longitudes at a pole.
        """
        if (
            not isfinite(lon)
            or not isfinite(lat)
            or abs(lon) > 180
            or abs(lat) > 90
        ):
            raise SphericalError.coordinate
        self._lon = 0 if abs(lat) == 90 or lon == 0 else (
            -180 if lon == 180 else lon
        )
        self._lat = 0 if lat == 0 else lat

    def longitude(self) -> Float64:
        """Degrees east in [-180,180), zero at either pole."""
        return self._lon

    def latitude(self) -> Float64:
        """Degrees north in [-90,90]."""
        return self._lat

    def __eq__(self, other: Self) -> Bool:
        """Exact equality of the canonical degree pairs."""
        return self._lat == other._lat and self._lon == other._lon

    def central_angle(self, other: Self) -> Float64:
        """Smaller central angle in [0,π] radians, including 0 and π."""
        return _Origin(self).project[1](other._lon, other._lat).angle()

    def distance(
        self, other: Self, radius: Float64 = 1
    ) raises SphericalError -> Float64:
        """Scale the central angle by a positive finite radius.

        Raise radius for an invalid scale and overflow on nonfinite output.
        """
        return _scaled(self.central_angle(other), radius)

    def _bearing[
        reverse: Bool
    ](self, other: Self) raises SphericalError -> Float64:
        var p = _Origin(self).project[1](other._lon, other._lat)
        if p.east == 0 and p.north == 0:
            raise SphericalError.ambiguous
        comptime if reverse:
            var h = atan2(-p.east, -p.north)
            return _heading(h)
        else:
            return _heading(atan2(p.east, p.north))

    def initial_bearing(self, other: Self) raises SphericalError -> Float64:
        """Initial direction on the shorter arc, clockwise from north.

        Return radians in [0,2π). Use the zero meridian at either pole.
        Raise ambiguous for coincident or antipodal endpoints or an
        unresolvable tangent.
        """
        return self._bearing[False](other)

    def final_bearing(self, other: Self) raises SphericalError -> Float64:
        """Forward direction on arrival in [0,2π) radians.

        Use the same polar convention and errors as initial_bearing.
        """
        return other._bearing[True](self)

    def distances[
        width: Int = 4
    ](
        self, points: ImmSpan[Self, _], radius: Float64 = 1
    ) raises SphericalError -> List[Float64]:
        """Own n distances in input order. O(1+n) time and result space.

        Choose width 1, 2, 4 or 8. Check radius even for empty input.
        Empty gives empty. On overflow no partial output escapes.
        """
        comptime assert width in (1, 2, 4, 8), "invalid spherical width"
        var center = _Origin(self)
        _check_radius(radius)
        var values = List[Float64](length=len(points), fill=0)
        var i = 0
        comptime V = SIMD[DType.float64, width]
        while len(points) - i >= width:
            var x = V(0)
            var y = V(0)
            comptime for j in range(width):
                x[j] = points[i + j]._lon
                y[j] = points[i + j]._lat
            var d = center.project[width](x, y).angle() * V(radius)
            if not isfinite(d).reduce_and():
                raise SphericalError.overflow
            # The loop guard accounts for the complete store.
            values.unsafe_ptr().unsafe_store(i, d)
            i += width
        while i < len(points):
            var p = points[i]
            var d = center.project[1](p._lon, p._lat).angle() * radius
            if not isfinite(d):
                raise SphericalError.overflow
            values[i] = d
            i += 1
        return values^
