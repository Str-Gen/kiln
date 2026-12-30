"""Report closed rectangle intersections. See docs/blue1/rectangle_intersections.md."""

from std.sys import size_of
from .bounds import upper_bound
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


struct _Live(Movable):
    # A priority search tree over fixed ranks by bottom. A node holds the
    # highest top among its live ranks that no ancestor holds. So below a
    # node without a rank there are none.
    var _tops: List[Int]
    var _slots: List[Int]
    var _leaves: Int

    def __init__(out self, var tops: List[Int]):
        self._leaves = 1
        while self._leaves < len(tops):
            self._leaves *= 2
        self._slots = List[Int](length=2 * self._leaves, fill=-1)
        self._tops = tops^

    def add(mut self, rank: Int):
        var held = rank
        var node = 1
        var half = self._leaves // 2
        while self._slots[node] >= 0:
            if self._tops[held] > self._tops[self._slots[node]]:
                swap(held, self._slots[node])
            # Distinct ranks part ways at or above the leaves.
            node = 2 * node + Int(held & half != 0)
            half //= 2
        self._slots[node] = held

    def remove(mut self, rank: Int):
        var node = 1
        var half = self._leaves // 2
        while self._slots[node] != rank:
            node = 2 * node + Int(rank & half != 0)
            half //= 2
        while node < self._leaves:
            var a = self._slots[2 * node]
            var b = self._slots[2 * node + 1]
            if a < 0 and b < 0:
                break
            var second = a < 0 or (b >= 0 and self._tops[b] > self._tops[a])
            self._slots[node] = b if second else a
            node = 2 * node + Int(second)
        self._slots[node] = -1

    def report(
        self,
        order: List[Int],
        id: Int,
        bottom: Int,
        limit: Int,
        mut stack: List[Tuple[Int, Int, Int]],
        mut r: RectangleIntersections,
    ) raises:
        # Emit live ranks below limit with tops from bottom up.
        stack.append((1, 0, self._leaves))
        while stack:
            var (node, low, width) = stack.pop()
            r.examined += 1
            var held = self._slots[node]
            if held < 0 or self._tops[held] < bottom:
                continue
            if held < limit:
                if len(r.pairs) >= Int.max // size_of[_Pair]() // 2:
                    raise Error("intersection output exceeds storage")
                var other = order[held]
                r.pairs.append((min(id, other), max(id, other)))
            width //= 2
            if width:
                if low + width < limit:
                    stack.append((2 * node + 1, low + width, width))
                stack.append((2 * node, low, width))


def _by_id[key: Int](pairs: List[_Pair], n: Int) -> List[_Pair]:
    # Stable counting sort on one ID.
    var ends = List[Int](length=n + 1, fill=0)
    for pair in pairs:
        ends[pair[key] + 1] += 1
    for i in range(n):
        ends[i + 1] += ends[i]
    var result = List[_Pair](length=len(pairs), fill=(0, 0))
    for pair in pairs:
        ref at = ends[pair[key]]
        result[at] = pair
        at += 1
    return result^


def rectangle_intersections(
    rects: List[IntRect],
) raises -> RectangleIntersections:
    """Borrow rectangles and return each intersecting i<j in lexicographic order.

    Include closed boundaries and zero-area rectangles. Empty gives zero
    counts. Reject reversed bounds, coordinates outside ±10⁹ and oversized
    storage. For k pairs, O(1+n log(n+1)+k) time and O(1+n+k) space.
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
    var tops = List[Int](capacity=n)
    for id in order:
        tops.append(rects[id].top)
    var active = _Live(tops^)
    var stack = List[Tuple[Int, Int, Int]]()
    var r = RectangleIntersections([], 0, 0)
    var live = 0
    for event in events:
        var id = event.id
        if event.start:
            var limit = upper_bound(
                Span(order),
                rects[id].top,
                key=lambda i {imm rects}: rects[i].bottom,
            )
            active.report(order, id, rects[id].bottom, limit, stack, r)
            active.add(rank[id])
            live += 1
            r.peak_active = max(r.peak_active, live)
        else:
            active.remove(rank[id])
            live -= 1
    r.pairs = _by_id[0](_by_id[1](r.pairs, n), n)
    return r^
