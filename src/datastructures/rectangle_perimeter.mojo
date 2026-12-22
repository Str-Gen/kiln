"""Two sweeps for rectilinear perimeter. See docs/blue1/rectangle_perimeter.md."""

from std.sys import size_of
from .convex_hull import IntPoint
from .rectangle_union import IntRect, _Event, _earlier
from .interval_coverage import IntervalCoverage

comptime _Length = SIMD[DType.uint128, 1]


def _boundary[swap: Bool](rects: List[IntRect]) raises -> _Length:
    var events = List[_Event](capacity=2 * len(rects))
    var endpoints = List[Int](capacity=2 * len(rects))
    for r in rects:
        if r.left == r.right or r.bottom == r.top:
            continue
        var start = r.bottom if swap else r.left
        var end = r.top if swap else r.right
        var low = r.left if swap else r.bottom
        var high = r.right if swap else r.top
        events.append(_Event(start, low, high, 1))
        events.append(_Event(end, low, high, -1))
        endpoints.append(low)
        endpoints.append(high)
    sort[stable=True](events, _earlier)
    var active = IntervalCoverage(endpoints)
    var length = _Length(0)
    var i = 0
    while i < len(events):
        var before = active.covered_length()
        var j = i
        while j < len(events) and events[j].x == events[i].x:
            if events[j].delta > 0:
                active.add(events[j].lo, events[j].hi)
            j += 1
        # The intermediate coverage is the union on the two sides.
        var both = active.covered_length()
        for k in range(i, j):
            if events[k].delta < 0:
                active.remove(events[k].lo, events[k].hi)
        length += _Length(both - before) + _Length(
            both - active.covered_length()
        )
        i = j
    return length


def rectangle_perimeter(rects: List[IntRect]) raises -> _Length:
    """Return exact union boundary length including holes. Borrow rectangles.

    Validate both corners within ±10⁹. Reject reversed or oversized
    inputs. Ignore zero-area shapes. Empty gives zero. O(1+n log(n+1))
    time and O(1+n) extra storage. The UInt128 result is independent.
    """
    if len(rects) > Int.max // size_of[_Event]() // 4:
        raise Error("oversized rectangle sweep")
    for r in rects:
        IntPoint(r.left, r.bottom)._check()
        IntPoint(r.right, r.top)._check()
        if r.left > r.right or r.bottom > r.top:
            raise Error("reversed rectangle")
    return _boundary[False](rects) + _boundary[True](rects)
