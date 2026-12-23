"""Report closed rectangle intersections. See docs/blue1/rectangle_intersections.md."""

from std.sys import size_of
from .rectangle_union import IntRect
from .kd_tree import _check_box

comptime _Pair = Tuple[Int, Int]
comptime _Count = SIMD[DType.uint128, 1]


@fieldwise_init
struct RectangleIntersections(Copyable, Movable):
    """Owned sorted ID pairs, peak simultaneous x intervals and tree nodes tested.
    """

    var pairs: List[_Pair]
    var peak_active: Int
    var examined: _Count


@fieldwise_init
struct _Event(ImplicitlyCopyable):
    var at: Int
    var id: Int
    var start: Bool


def _earlier(a: _Event, b: _Event) -> Bool:
    if a.at != b.at:
        return a.at < b.at
    if a.start != b.start:
        return a.start
    return a.id < b.id


def _before(a: _Pair, b: _Pair) -> Bool:
    return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1])


def _set(mut top: List[Int], i: Int, lo: Int, hi: Int, pos: Int, value: Int):
    if hi - lo == 1:
        top[i] = value
        return
    var mid = lo + (hi - lo) // 2
    if pos < mid:
        _set(top, 2 * i, lo, mid, pos, value)
    else:
        _set(top, 2 * i + 1, mid, hi, pos, value)
    top[i] = max(top[2 * i], top[2 * i + 1])


def _report(
    rects: List[IntRect],
    order: List[Int],
    top: List[Int],
    i: Int,
    lo: Int,
    hi: Int,
    id: Int,
    mut r: RectangleIntersections,
) raises:
    r.examined += 1
    if top[i] < rects[id].bottom or rects[order[lo]].bottom > rects[id].top:
        return
    if hi - lo == 1:
        if len(r.pairs) >= Int.max // size_of[_Pair]() // 2:
            raise Error("intersection output exceeds storage")
        var j = order[lo]
        r.pairs.append((min(id, j), max(id, j)))
        return
    var mid = lo + (hi - lo) // 2
    _report(rects, order, top, 2 * i, lo, mid, id, r)
    _report(rects, order, top, 2 * i + 1, mid, hi, id, r)


def rectangle_intersections(
    rects: List[IntRect],
) raises -> RectangleIntersections:
    """Borrow rectangles and return each intersecting i<j in lexicographic order.

    Include closed boundaries and zero-area rectangles. Empty gives zero
    counts. Reject reversed bounds, coordinates outside ±10⁹ and oversized
    storage. For k pairs, O(1+(n+k)log(n+1)) time and O(1+n+k) space.
    """
    var n = len(rects)
    if n > Int.max // size_of[_Event]() // 4:
        raise Error("oversized intersection sweep")
    var events = List[_Event](capacity=2 * n)
    var order = List[Int](capacity=n)
    for i in range(n):
        _check_box(rects[i])
        events.append(_Event(rects[i].left, i, True))
        events.append(_Event(rects[i].right, i, False))
        order.append(i)
    sort[stable=True](events, _earlier)
    sort[stable=True](order, lambda a, b: rects[a].bottom < rects[b].bottom)
    var rank = List[Int](length=n, fill=0)
    for i in range(n):
        rank[order[i]] = i
    var top = List[Int](length=4 * n, fill=Int.min)
    var r = RectangleIntersections([], 0, 0)
    var live = 0
    for event in events:
        var id = event.id
        if event.start:
            _report(rects, order, top, 1, 0, n, id, r)
            _set(top, 1, 0, n, rank[id], rects[id].top)
            live += 1
            r.peak_active = max(r.peak_active, live)
        else:
            _set(top, 1, 0, n, rank[id], Int.min)
            live -= 1
    sort[stable=True](r.pairs, _before)
    return r^
