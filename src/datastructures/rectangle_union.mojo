"""Compressed coverage sweep. See docs/blue1/rectangle_union.md."""
from .convex_hull import IntPoint


@fieldwise_init
struct IntRect(Copyable, Movable):
    var left: Int
    var bottom: Int
    var right: Int
    var top: Int


@fieldwise_init
struct _Event(Copyable, Movable):
    var x: Int
    var lo: Int
    var hi: Int
    var delta: Int


def _earlier(a: _Event, b: _Event) -> Bool:
    return a.x < b.x


def _update(
    ys: List[Int],
    mut cover: List[Int],
    mut lengths: List[Int],
    node: Int,
    l: Int,
    r: Int,
    event: _Event,
):
    if event.lo <= ys[l] and ys[r] <= event.hi:
        cover[node] += event.delta
    else:
        var mid = (l + r) // 2
        if event.lo < ys[mid]:
            _update(ys, cover, lengths, 2 * node, l, mid, event)
        if event.hi > ys[mid]:
            _update(ys, cover, lengths, 2 * node + 1, mid, r, event)
    if cover[node]:
        lengths[node] = ys[r] - ys[l]
    elif l + 1 == r:
        lengths[node] = 0
    else:
        lengths[node] = lengths[2 * node] + lengths[2 * node + 1]


def rectangle_union_area(rects: List[IntRect]) raises -> Int:
    if len(rects) > Int.max // 128:
        raise Error("sweep too large")
    var events = List[_Event]()
    var ys = List[Int]()
    for a in rects:
        IntPoint(a.left, a.bottom)._check()
        IntPoint(a.right, a.top)._check()
        if a.left > a.right or a.bottom > a.top:
            raise Error("reversed rectangle")
        if a.left == a.right or a.bottom == a.top:
            continue
        events.append(_Event(a.left, a.bottom, a.top, 1))
        events.append(_Event(a.right, a.bottom, a.top, -1))
        ys.append(a.bottom)
        ys.append(a.top)
    if not len(events):
        return 0
    sort[stable=True](events, _earlier)
    sort[stable=True](ys)
    var k = 1
    for i in range(1, len(ys)):
        if ys[i] != ys[k - 1]:
            ys[k] = ys[i]
            k += 1
    var cover = List[Int](length=4 * k, fill=0)
    var lengths = cover.copy()
    var area = 0
    var last = events[0].x
    for e in events:
        area += (e.x - last) * lengths[1]
        _update(ys, cover, lengths, 1, 0, k - 1, e)
        last = e.x
    return area
