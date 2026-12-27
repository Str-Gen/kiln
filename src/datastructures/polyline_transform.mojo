"""Simplify and subdivide borrowed planar integer paths."""

from std.collections import ImmSpan
from std.math import isfinite, sqrt
from std.memory import bitcast
from std.sys import size_of
from .ball_tree import Point
from .convex_hull import IntPoint, _turn
from .polyline_index import _interpolate
from .segment_projection import _squared_length


trait SegmentDeviation:
    """Supply comparable scores on one closed segment at a time.

    All points have coordinates within ±10⁹. Given the same endpoints,
    higher scores represent greater deviations. Exceeding the limit is
    equivalent to exceeding the requested tolerance. Use a total order
    without NaNs. Pure methods can raise for unsupported geometry.
    """

    comptime Score: Comparable & ImplicitlyCopyable & Deinitable

    @staticmethod
    def limit(
        a: IntPoint, b: IntPoint, tolerance: Float64
    ) raises -> Self.Score:
        """Map a finite nonnegative tolerance to this segment's units."""
        ...

    @staticmethod
    def score(p: IntPoint, a: IntPoint, b: IntPoint) raises -> Self.Score:
        """Measure p against ab in the same units as limit."""
        ...


comptime _U = SIMD[.uint128, 1]


def _check_tolerance(tolerance: Float64) raises:
    if not isfinite(tolerance) or tolerance < 0:
        raise Error("simplification requires a finite nonnegative tolerance")


def _limit(length2: Int, tolerance: Float64) -> _U:
    # Each nonzero scaled squared deviation is at least one.
    if tolerance < 2.3283064365386963e-10:
        return 0
    if tolerance >= 4294967296.0:
        return _U.max
    # floor(length2 * tolerance²), exactly. The 53-bit significand
    # squared times a 63-bit length fits three 64-bit limbs. The shift
    # ranges from 42 through 168 and the result fits two limbs.
    var bits = bitcast[.uint64](tolerance)
    var m = _U((bits & 0x000FFFFFFFFFFFFF) | 0x0010000000000000)
    var square = m * m
    var shift = 2 * (1075 - Int(bits >> 52))
    var low = _U(UInt64(square)) * _U(length2)
    var high = (square >> 64) * _U(length2) + (low >> 64)
    if shift >= 64:
        return high >> _U(shift - 64)
    return (high << _U(64 - shift)) | _U(UInt64(low) >> UInt64(shift))


struct EuclideanDeviation(SegmentDeviation):
    """Compare squared distances multiplied by max(1, squared length).

    The segment supplies a common denominator for every candidate.
    Scores and threshold decisions use exact fixed-width integers.
    """

    comptime Score = _U

    @staticmethod
    def limit(a: IntPoint, b: IntPoint, tolerance: Float64) raises -> _U:
        """Validate inputs and return the clamped integer limit in O(1)."""
        _check_tolerance(tolerance)
        a._check()
        b._check()
        return _limit(max(1, _squared_length(a, b)), tolerance)

    @staticmethod
    def score(p: IntPoint, a: IntPoint, b: IntPoint) raises -> _U:
        """Validate inputs and return a scaled squared distance in O(1)."""
        p._check()
        a._check()
        b._check()
        return _euclidean(p, a, b, _squared_length(a, b))


def _euclidean(p: IntPoint, a: IntPoint, b: IntPoint, d: Int) -> _U:
    # All three points were checked. d is the squared length of ab.
    var dot = (p.x - a.x) * (b.x - a.x) + (p.y - a.y) * (b.y - a.y)
    if dot <= 0:
        return _U(_squared_length(p, a)) * _U(max(1, d))
    if dot >= d:
        return _U(_squared_length(p, b)) * _U(d)
    var cross = _U(abs(_turn(a, b, p)))
    return cross * cross


def simplify_polyline[
    Metric: SegmentDeviation = EuclideanDeviation
](points: ImmSpan[IntPoint, _], tolerance: Float64) raises -> List[Int]:
    """Return original indices retained by Douglas–Peucker simplification.

    Borrow points unchanged. Require finite tolerance >= 0 and coordinates
    in ±10⁹. Split at the first maximum strictly above tolerance. Keep
    both endpoints even when equal. Empty gives [], a singleton gives [0].
    O(1+n²) worst-case work with constant-cost policy calls. O(1+n)
    extra space including the independent result. Propagate policy errors.
    """
    _check_tolerance(tolerance)
    for p in points:
        p._check()
    var ids = List[Int](capacity=len(points))
    if not len(points):
        return ids^
    var stack = List[Tuple[Int, Int]]()
    if len(points) > 1:
        stack.append((0, len(points) - 1))
    while stack:
        var (lo, hi) = stack.pop()
        var split = -1
        if hi - lo > 1:
            ref a = points[lo]
            ref b = points[hi]
            comptime if Metric == EuclideanDeviation:
                var d = _squared_length(a, b)
                var best = _limit(max(1, d), tolerance)
                for i in range(lo + 1, hi):
                    var value = _euclidean(points[i], a, b, d)
                    if best < value:
                        best = value
                        split = i
            else:
                var best = Metric.limit(a, b, tolerance)
                for i in range(lo + 1, hi):
                    var value = Metric.score(points[i], a, b)
                    if best < value:
                        best = value
                        split = i
        if split < 0:
            ids.append(lo)
        else:
            # Visit left first. Each terminal interval contributes its
            # left vertex once. Append the final right vertex just once.
            stack.append((split, hi))
            stack.append((lo, split))
    ids.append(len(points) - 1)
    return ids^


comptime _MAX_POINTS = Int.max // size_of[Point[2]]()


def _pieces(a: IntPoint, b: IntPoint, limit: Float64) raises -> Int:
    var ratio = sqrt(Float64(_squared_length(a, b))) / limit
    if not ratio < Float64(_MAX_POINTS):
        raise Error("densified segment is too large")
    return Int(ratio) + 1


def densify_polyline(
    points: ImmSpan[IntPoint, _],
    max_length: Float64,
    *,
    max_points: Int = Int.max,
) raises -> List[Point[2]]:
    """Return an independent path of original and interpolated vertices.

    Borrow points unchanged. Require finite max_length > 0, nonnegative
    max_points and coordinates in ±10⁹. Insert floor(length/max_length)
    points per edge, using binary64 lengths and equal subdivisions.
    Preserve duplicates, singleton and empty paths. Check the output
    budget and allocation arithmetic before creating the result.
    O(1+n+m) time for m output points and O(1) scratch beyond them.
    """
    if not isfinite(max_length) or max_length <= 0:
        raise Error("densification requires a finite positive length")
    var bound = min(max_points, _MAX_POINTS)
    if bound < len(points):
        raise Error("point budget smaller than input")
    for p in points:
        p._check()
    var count = min(1, len(points))
    for i in range(1, len(points)):
        var pieces = _pieces(points[i - 1], points[i], max_length)
        if pieces > bound - count:
            raise Error("densified path exceeds point budget")
        count += pieces
    var result = List[Point[2]](capacity=count)
    for i in range(len(points)):
        ref b = points[i]
        if i:
            ref a = points[i - 1]
            var pieces = _pieces(a, b, max_length)
            for j in range(1, pieces):
                result.append(_interpolate(a, b, Float64(j) / Float64(pieces)))
        result.append(Point[2]([Float64(b.x), Float64(b.y)]))
    return result^
