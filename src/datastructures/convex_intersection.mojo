"""Closed convex intersections. See docs/blue1/convex_intersection.md."""

from std.sys import size_of
from .clip_segment import _ClipRange
from .convex_hull import IntPoint, _turn
from .rational_point import RationalPoint
from .ring_simplicity import _ring_size, ring_simplicity
from .ring_convexity import ring_convexity

comptime _Big = SIMD[DType.int256, 1]


def _before(a: RationalPoint, b: RationalPoint) -> Bool:
    var left = _Big(a.x) * _Big(b.denominator)
    var right = _Big(b.x) * _Big(a.denominator)
    if left != right:
        return left < right
    return _Big(a.y) * _Big(b.denominator) < _Big(b.y) * _Big(a.denominator)


def _left(a: RationalPoint, b: RationalPoint, c: RationalPoint) -> Bool:
    # Homogeneous 3x3 determinant. Only called for points obtained
    # directly from bounded integer edges, with denominator <= 8·10^18.
    var ad = _Big(a.denominator)
    var bd = _Big(b.denominator)
    var cd = _Big(c.denominator)
    return (
        _Big(a.x) * (_Big(b.y) * cd - _Big(c.y) * bd)
        + _Big(b.x) * (_Big(c.y) * ad - _Big(a.y) * cd)
        + _Big(c.x) * (_Big(a.y) * bd - _Big(b.y) * ad)
    ) > 0


def _boundary(var points: List[RationalPoint]) -> List[RationalPoint]:
    if not points:
        return []
    sort[stable=True](points, _before)
    var n = len(points)
    if points[0] == points[n - 1]:
        return [points[0]]
    var result = List[RationalPoint](capacity=2 * n)
    for side in range(2):
        var base = len(result)
        for j in range(n):
            var i = j if side == 0 else n - 1 - j
            ref p = points[i]
            if j and p == points[i - 1 if side == 0 else i + 1]:
                continue
            while len(result) >= base + 2 and not _left(
                result[len(result) - 2], result[len(result) - 1], p
            ):
                _ = result.pop()
            result.append(p)
        _ = result.pop()
    # Do not keep capacity proportional to both polygons for a small hit.
    return List[RationalPoint](
        length=len(result), fill_with=lambda i: result[i]
    )


def _clip_edges(
    source: List[IntPoint],
    window: List[IntPoint],
    mut points: List[RationalPoint],
) raises:
    for i in range(len(source)):
        ref a = source[i]
        ref b = source[(i + 1) % len(source)]
        var span = _ClipRange()
        var visible = True
        for j in range(len(window)):
            ref c = window[j]
            ref d = window[(j + 1) % len(window)]
            if not span.require_nonnegative(_turn(c, d, a), _turn(c, d, b)):
                visible = False
                break
        if visible:
            var edge = span.endpoints(a, b)
            points.append(edge.start)
            points.append(edge.end)


def _corner(ring: List[IntPoint], n: Int, i: Int) -> Bool:
    return (
        _turn(ring[n - 1 if i == 0 else i - 1], ring[i], ring[(i + 1) % n]) != 0
    )


struct ConvexPolygon(Copyable, Movable, Sized):
    """Own the counterclockwise extreme corners of a validated polygon.

    Index once, then borrow for intersections. Copies are independent.
    """

    var _corners: List[IntPoint]

    def __init__(out self, ring: List[IntPoint]) raises:
        """Borrow a simple convex ring in either winding. Allow one closure.

        Reject non-simple, short, concave or out-of-range input. O(r²+1)
        time for r entries and O(n) retained space for n corners.
        """
        if not ring_simplicity(ring).simple:
            raise Error("expected a simple polygon")
        var kind = ring_convexity(ring)
        if not kind.convex:
            raise Error("expected a convex polygon")
        var n = _ring_size(ring)
        var count = 0
        for i in range(n):
            count += Int(_corner(ring, n, i))
        var corners = List[IntPoint](capacity=count)
        for i in range(n):
            if _corner(ring, n, i):
                corners.append(ring[i].copy())
        if not kind.counterclockwise:
            corners.reverse()
        self._corners = corners^

    def __len__(self) -> Int:
        """Count extreme corners in O(1). Always at least three."""
        return len(self._corners)

    def intersection(self, other: Self) raises -> List[RationalPoint]:
        """Borrow both polygons. Own exact extreme points of their intersection.

        Empty for disjoint sets. Otherwise start at the least (x,y) and
        traverse counterclockwise, without closing repetition. Include
        isolated point and segment contacts. For n and m corners, use
        O(nm+(n+m) log(n+m)) time and O(n+m) space. Reject size overflow.
        """
        var count = len(self) + len(other)
        if count > Int.max // size_of[RationalPoint]() // 4:
            raise Error("polygon intersection capacity overflow")
        var points = List[RationalPoint](capacity=2 * count)
        _clip_edges(self._corners, other._corners, points)
        _clip_edges(other._corners, self._corners, points)
        return _boundary(points^)
