"""Spherical positions and local tangent planes. See docs/spherical-paths.md."""

from std.collections import ImmSpan
from std.math import abs, atan2, cos, hypot, isfinite, pi, sin, sqrt

from ._reduced_trig import _reduced_trig

comptime _Rad = Float64(pi) / 180


@inline(.always)
def _latitude_pair[
    w: Int, //
](lat: SIMD[.float64, w]) -> Tuple[SIMD[.float64, w], SIMD[.float64, w]]:
    # Preserve the polar residual before converting degrees to radians.
    var a = abs(lat)
    var high = a.gt(45)
    var (c, s) = _reduced_trig(min(a, 90 - a) * _Rad)
    var y = high.select(c, s)
    return high.select(s, c), lat.lt(0).select(-y, y)


enum SphericalError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid input, unresolved direction or distance overflow."""

    case coordinate
    case radius
    case overflow
    case ambiguous
    case fraction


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


def _norm[
    w: Int
](x: SIMD[DType.float64, w], y: SIMD[DType.float64, w]) -> SIMD[
    DType.float64, w
]:
    # Only unit-frame projections enter here. Squaring cannot overflow.
    # Fall back to the scaled stdlib norm before underflow can matter.
    var square = x * x + y * y
    if square.lt(1e-280).reduce_or():
        return hypot(x, y)
    return sqrt(square)


@fieldwise_init
struct _Frame[w: Int](ImplicitlyCopyable):
    """Unit vectors resolved on the east, north and outward axes."""

    comptime V = SIMD[DType.float64, Self.w]
    var east: Self.V
    var north: Self.V
    var up: Self.V

    def angle(self) -> Self.V:
        return atan2(_norm[Self.w](self.east, self.north), self.up)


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

    def _meridian[
        w: Int
    ](self, lon: SIMD[DType.float64, w]) -> Tuple[
        SIMD[DType.float64, w], SIMD[DType.bool, w]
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
        return h, half

    def separation[
        w: Int
    ](self, lon: SIMD[DType.float64, w], lat: SIMD[DType.float64, w]) -> SIMD[
        DType.float64, w
    ]:
        # Compute both squared half angles from nonnegative terms.
        # Neither small endpoint comes from subtracting nearly equal values.
        comptime V = SIMD[DType.float64, w]
        var (h, half) = self._meridian[w](lon)
        var x = sin(h * V(_Rad / 2))
        var q = x * x
        var a = sin((lat - V(self.lat)) * V(_Rad / 2))
        var b = sin((lat + V(self.lat)) * V(_Rad / 2))
        var c = V(self.c) * sin((90 - abs(lat)) * V(_Rad))
        var u = a * a + c * half.select(1 - q, q)
        var v = b * b + c * half.select(q, 1 - q)
        if min(u, v).lt(1e-280).reduce_or():
            return self.project[w](lon, lat).angle()
        return 2 * atan2(sqrt(u), sqrt(v))

    def project[
        w: Int, reduced: Bool = False
    ](self, lon: SIMD[DType.float64, w], lat: SIMD[DType.float64, w]) -> _Frame[
        w
    ]:
        comptime V = SIMD[DType.float64, w]
        var (h, half) = self._meridian[w](lon)
        var sign = half.select(V(-1), V(1))
        var offset = lat - sign * V(self.lat)
        var z: V
        var sd: V
        var y: V
        var r: V
        var delta: V
        comptime if reduced:
            var half_pair = _reduced_trig(h * V(_Rad / 2))
            z = half_pair[1]
            sd = sign * (2 * z * half_pair[0])
            var pair = _latitude_pair(lat)
            y = pair[1]
            r = pair[0]
            delta = _latitude_pair(abs(offset).le(90).select(offset, V(0)))[1]
        else:
            z = sin(h * V(_Rad / 2))
            sd = sign * sin(h * V(_Rad))
            y = sin(lat * V(_Rad))
            r = sin((90 - abs(lat)) * V(_Rad))
            delta = sin(offset * V(_Rad))
        var q = 2 * z * z
        var cd = sign * (1 - q)
        # Reorganize the north projection near coincidence and near
        # antipodes. Outside this latitude band use the dot product
        # directly so opposite near-pole latitudes stay resolved.
        var north = (
            abs(offset)
            .le(90)
            .select(
                delta + sign * V(self.s) * r * q,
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
            var d = center.separation[width](x, y) * V(radius)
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


struct GreatCircleArc(ImplicitlyCopyable):
    """Directed shorter arc between two spherical positions.

    Own both points and cache the tangent frame. Scalar operations
    take O(1) time and space. No operation changes the inputs.
    """

    var _a: SphericalPoint
    var _b: SphericalPoint
    var _origin: _Origin
    var _east: Float64
    var _north: Float64
    var _angle: Float64

    def __init__(
        out self, a: SphericalPoint, b: SphericalPoint
    ) raises SphericalError:
        """Allow constant arcs. Raise ambiguous at antipodes or a lost tangent.
        """
        var origin = _Origin(a)
        var v = origin.project[1](b._lon, b._lat)
        var m = max(abs(v.east), abs(v.north))
        var e: Float64 = 0
        var n: Float64 = 0
        if m == 0:
            if a != b:
                raise SphericalError.ambiguous
        else:
            # Normalize after scaling even for subnormal components.
            e = v.east / m
            n = v.north / m
            var length = sqrt(e * e + n * n)
            e /= length
            n /= length
        self._a = a
        self._b = b
        self._origin = origin
        self._east = e
        self._north = n
        self._angle = v.angle()

    def start(self) -> SphericalPoint:
        """Return the starting point by value."""
        return self._a

    def end(self) -> SphericalPoint:
        """Return the ending point by value."""
        return self._b

    def angle(self) -> Float64:
        """Central angle in [0,π] radians, zero for a constant arc."""
        return self._angle

    def _rotate[
        w: Int
    ](self, delta: SIMD[DType.float64, w]) -> Tuple[
        SIMD[DType.float64, w], SIMD[DType.float64, w]
    ]:
        comptime V = SIMD[DType.float64, w]
        var s = sin(delta)
        var c = cos(delta)
        var north = s * V(self._north)
        var x = c * V(self._origin.c) - north * V(self._origin.s)
        var y = s * V(self._east)
        var z = c * V(self._origin.s) + north * V(self._origin.c)
        var lon = V(self._a._lon) + atan2(y, x) / V(_Rad)
        lon = lon.ge(180).select(lon - 360, lon.lt(-180).select(lon + 360, lon))
        var lat = atan2(z, _norm[w](x, y)) / V(_Rad)
        return lon, min(V(90), max(V(-90), lat))

    def at(self, fraction: Float64) raises SphericalError -> SphericalPoint:
        """Point at a finite fraction in [0,1] of the arc, else raise fraction.

        Copy the exact endpoints at 0 and 1. Constant arcs stay fixed.
        """
        if not (fraction >= 0 and fraction <= 1):
            raise SphericalError.fraction
        if fraction == 0 or self._a == self._b:
            return self._a
        if fraction == 1:
            return self._b
        var (lon, lat) = self._rotate[1](fraction * self._angle)
        return SphericalPoint(lon, lat)

    def sample[
        width: Int = 4
    ](self, fractions: ImmSpan[Float64, _]) raises SphericalError -> List[
        SphericalPoint
    ]:
        """Own n interpolated points in input order. Empty gives empty.

        Use at's fraction checks with no partial output. Width 1, 2, 4
        or 8. O(1+n) time and output space, O(1) temporary space.
        """
        comptime assert width in (1, 2, 4, 8), "invalid spherical width"
        comptime V = SIMD[DType.float64, width]
        var result = List[SphericalPoint](capacity=len(fractions))
        var i = 0
        while len(fractions) - i >= width:
            # A full block remains, with no alignment requirement.
            var f = fractions.unsafe_ptr().unsafe_load[width=width](i)
            if not (f.ge(0) & f.le(1)).reduce_and():
                raise SphericalError.fraction
            var (lon, lat) = self._rotate[width](f * V(self._angle))
            comptime for j in range(width):
                if f[j] == 0 or self._a == self._b:
                    result.append(self._a)
                elif f[j] == 1:
                    result.append(self._b)
                else:
                    result.append(SphericalPoint(lon[j], lat[j]))
            i += width
        while i < len(fractions):
            result.append(self.at(fractions[i]))
            i += 1
        return result^

    def _track(self, v: _Frame[1]) -> Tuple[Float64, Float64]:
        # Tangent and left normal in the oriented great-circle frame.
        var along = v.east * self._east + v.north * self._north
        var left = v.north * self._east - v.east * self._north
        return along, atan2(left, _norm[1](v.up, along))

    def cross_track(
        self, point: SphericalPoint, radius: Float64 = 1
    ) raises SphericalError -> Float64:
        """Signed distance to the full great circle. Left is positive.

        Raise ambiguous for a constant arc. Require positive finite
        radius. Raise overflow if the scaled result is not finite.
        """
        if self._a == self._b:
            raise SphericalError.ambiguous
        if point == self._a or point == self._b:
            return _scaled(0, radius)
        var v = self._origin.project[1](point._lon, point._lat)
        var (_, angle) = self._track(v)
        return _scaled(angle, radius)

    def _nearest(self, point: SphericalPoint) -> Tuple[Float64, Float64]:
        if point == self._a:
            return 0.0, 0.0
        if point == self._b:
            return 0.0, 1.0
        var v = self._origin.project[1](point._lon, point._lat)
        if self._angle == 0:
            return v.angle(), 0.0
        var (along, h) = self._track(v)
        if along == 0 and v.up == 0:
            return abs(h), 0.0
        if along >= 0:
            var delta = atan2(abs(along), v.up)
            if delta <= self._angle:
                return abs(h), delta / self._angle
        # A foot outside the short arc leaves two candidate endpoints.
        # An angle behind the start may still be nearer the end.
        var a = v.angle()
        var b = self._b.central_angle(point)
        if b < a:
            return b, 1.0
        return a, 0.0

    def distance_to(
        self, point: SphericalPoint, radius: Float64 = 1
    ) raises SphericalError -> Float64:
        """Distance to the finite arc or its only point if constant.

        Require positive finite radius. Raise overflow on nonfinite output.
        """
        var (d, _) = self._nearest(point)
        return _scaled(d, radius)

    def closest(
        self, point: SphericalPoint
    ) raises SphericalError -> Tuple[SphericalPoint, Float64]:
        """Nearest position and its fraction in [0,1].

        Return the start and zero for a constant arc or computed tie.
        """
        var (_, t) = self._nearest(point)
        return self.at(t), t
