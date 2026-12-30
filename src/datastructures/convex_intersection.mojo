"""Closed convex intersections. See docs/blue1/convex_intersection.md."""

from std.collections import ImmSpan
from std.sys import size_of
from .clip_segment import _ClipRange
from .convex_hull import IntPoint, _turn
from .convex_hull import _before as _before_corner
from .rational_point import RationalPoint
from .ring_simplicity import _is_simple, _ring_size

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


def _boundary(points: List[RationalPoint]) -> List[RationalPoint]:
    # Points in lexicographic order, possibly repeated.
    if not points:
        return []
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


def _merge(
    a: List[RationalPoint], b: List[RationalPoint]
) -> List[RationalPoint]:
    var result = List[RationalPoint](capacity=len(a) + len(b))
    var i = 0
    var j = 0
    while i < len(a) and j < len(b):
        if _before(b[j], a[i]):
            result.append(b[j])
            j += 1
        else:
            result.append(a[i])
            i += 1
    result.extend(a[i:])
    result.extend(b[j:])
    return result^


@fieldwise_init
struct _Chain(ImplicitlyCopyable):
    # Edges of one side by increasing x, without vertical ones. Edge i
    # leaves corner i. The upper side runs against the polygon's order.
    var first: Int
    var step: Int
    var count: Int


def _next(corners: ImmSpan[IntPoint, _], i: Int) -> Int:
    return i + 1 if i + 1 < len(corners) else 0


def _chains(corners: ImmSpan[IntPoint, _]) -> Tuple[_Chain, _Chain]:
    # Corner zero is the lexicographic minimum of at least three.
    var n = len(corners)
    var lower = 0
    while corners[lower].x < corners[_next(corners, lower)].x:
        lower += 1
    var last = n - 1
    if corners[last].x == corners[0].x:
        last -= 1
    var upper = last - lower + 1
    if corners[lower].x == corners[_next(corners, lower)].x:
        upper -= 1
    return _Chain(0, 1, lower), _Chain(last, -1, upper)


def _clip_chain(
    source: ImmSpan[IntPoint, _],
    chain: _Chain,
    window: ImmSpan[IntPoint, _],
    sides: Tuple[_Chain, _Chain],
) raises -> List[RationalPoint]:
    # Above any x the window lies between one edge of each side. So an
    # edge needs only the window's x range and the edges whose own range
    # touches its own. Both advance together, for a linear number of pairs.
    var points = List[RationalPoint](capacity=2 * chain.count)
    var left = window[0].x
    var right = window[sides[0].count].x
    var cursors = [0, 0]
    for k in range(chain.count):
        var i = chain.first + chain.step * k
        ref a = source[i]
        ref b = source[_next(source, i)]
        var low = min(a.x, b.x)
        var high = max(a.x, b.x)
        var span = _ClipRange()
        var visible = span.require_nonnegative(
            a.x - left, b.x - left
        ) and span.require_nonnegative(right - a.x, right - b.x)
        for s, side in enumerate([sides[0], sides[1]]):
            var j = cursors[s]
            while visible and j < side.count:
                var at = side.first + side.step * j
                ref c = window[at]
                ref d = window[_next(window, at)]
                if min(c.x, d.x) > high:
                    break
                if max(c.x, d.x) < low:
                    cursors[s] = j + 1
                else:
                    visible = span.require_nonnegative(
                        _turn(c, d, a), _turn(c, d, b)
                    )
                j += 1
        if visible:
            var edge = span.endpoints(a, b)
            points.append(edge.start if chain.step > 0 else edge.end)
            points.append(edge.end if chain.step > 0 else edge.start)
    return points^


def _clip_vertical(
    source: ImmSpan[IntPoint, _], i: Int, window: ImmSpan[IntPoint, _]
) raises -> List[RationalPoint]:
    # Both ends of edge i inside the window, or nothing. A nonvertical
    # edge belongs to a chain.
    ref a = source[i]
    ref b = source[_next(source, i)]
    if a.x != b.x:
        return []
    var span = _ClipRange()
    for j in range(len(window)):
        ref c = window[j]
        ref d = window[_next(window, j)]
        if not span.require_nonnegative(_turn(c, d, a), _turn(c, d, b)):
            return []
    var edge = span.endpoints(a, b)
    if a.y < b.y:
        return [edge.start, edge.end]
    return [edge.end, edge.start]


def _clip_edges(
    source: ImmSpan[IntPoint, _], window: ImmSpan[IntPoint, _]
) raises -> List[RationalPoint]:
    var edges = _chains(source)
    var sides = _chains(window)
    return _merge(
        _merge(
            _clip_chain(source, edges[0], window, sides),
            _clip_chain(source, edges[1], window, sides),
        ),
        _merge(
            _clip_vertical(source, len(source) - 1, window),
            _clip_vertical(source, edges[0].count, window),
        ),
    )


def _orientation(ring: List[IntPoint], n: Int) -> Int:
    # One for a convex ring in counterclockwise order, minus one for
    # clockwise, else zero. When every turn has one sign and is below a
    # half circle, the ring is convex exactly if its edge directions go
    # round once. They enter the upper half plane once per round.
    var left = False
    var right = False
    var rounds = 0
    for i in range(n):
        ref a = ring[n - 1 if i == 0 else i - 1]
        ref b = ring[i]
        ref c = ring[i + 1 if i + 1 < n else 0]
        var u = b.x - a.x
        var v = b.y - a.y
        var x = c.x - b.x
        var y = c.y - b.y
        var turn = u * y - v * x
        if turn == 0 and u * x + v * y <= 0:
            return 0
        left = left or turn > 0
        right = right or turn < 0
        var was_upper = v > 0 or (v == 0 and u > 0)
        var is_upper = y > 0 or (y == 0 and x > 0)
        rounds += Int(is_upper and not was_upper)
    if left == right or rounds != 1:
        return 0
    return 1 if left else -1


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

        Reject non-simple, short, concave or out-of-range input. O(1+r)
        time for r accepted entries and O(n) retained space for n corners.
        Telling concave from non-simple takes O(r log r) time and O(r)
        space on rejection.
        """
        var n = _ring_size(ring)
        var turning = _orientation(ring, n) if n >= 3 else 0
        if turning == 0:
            if not _is_simple(ring):
                raise Error("expected a simple polygon")
            raise Error("expected a convex polygon")
        var count = 0
        var start = -1
        for i in range(n):
            if _corner(ring, n, i):
                count += 1
                if start < 0 or _before_corner(ring[i], ring[start]):
                    start = i
        # Counterclockwise from the lexicographic minimum.
        var corners = List[IntPoint](capacity=count)
        var i = start
        for _ in range(n):
            if _corner(ring, n, i):
                corners.append(ring[i].copy())
            i += turning
            if i == n:
                i = 0
            elif i < 0:
                i = n - 1
        self._corners = corners^

    def __len__(self) -> Int:
        """Count extreme corners in O(1). Always at least three."""
        return len(self._corners)

    def intersection(self, other: Self) raises -> List[RationalPoint]:
        """Borrow both polygons. Own exact extreme points of their intersection.

        Empty for disjoint sets. Otherwise start at the least (x,y) and
        traverse counterclockwise, without closing repetition. Include
        isolated point and segment contacts. O(n+m) worst-case time and
        space for n and m corners. Reject size overflow.
        """
        var count = len(self) + len(other)
        if count > Int.max // size_of[RationalPoint]() // 4:
            raise Error("polygon intersection capacity overflow")
        return _boundary(
            _merge(
                _clip_edges(self._corners, other._corners),
                _clip_edges(other._corners, self._corners),
            )
        )
