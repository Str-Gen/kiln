"""Exact discrete planar distance decisions with a final rounded square root."""

from std.bit import log2_floor
from .scan import _shift_indices
from std.collections import ImmSpan
from std.math import sqrt
from .convex_hull import IntPoint
from .kd_nearest import _bound
from .rectangle_union import IntRect
from .segment_projection import _squared_length
from .selection import nth_element


def _validate[
    width: Int
](a: ImmSpan[IntPoint, _], b: ImmSpan[IntPoint, _]) raises:
    comptime assert width in (1, 2, 4, 8, 16), "invalid polyline width"
    if not len(a) or not len(b):
        raise Error("discrete distance requires two nonempty paths")
    for p in a:
        p._check()
    for q in b:
        q._check()


def _distances[
    width: Int
](p: IntPoint, row: ImmSpan[IntPoint, _], i: Int) -> SIMD[.int, width]:
    # The caller supplies a full group. Do not rely on IntPoint layout.
    comptime V = SIMD[.int, width]
    var x = V(0)
    var y = V(0)
    comptime for j in range(width):
        x[j] = row[i + j].x
        y[j] = row[i + j].y
    var dx = x - V(p.x)
    var dy = y - V(p.y)
    return dx * dx + dy * dy


def _frechet[
    width: Int
](rows: ImmSpan[IntPoint, _], columns: ImmSpan[IntPoint, _]) -> Int:
    # The endpoints are mandatory. If a diagonal walk, followed by
    # steps along the last column, meets this bound it is optimal.
    var last = len(columns) - 1
    var limit = max(
        _squared_length(rows[0], columns[0]),
        _squared_length(rows[len(rows) - 1], columns[last]),
    )
    var step = 1
    while (
        step < len(rows) - 1
        and _squared_length(rows[step], columns[min(last, step)]) <= limit
    ):
        step += 1
    if step >= len(rows) - 1:
        return limit
    # A virtual predecessor of cost zero starts the first pair.
    var costs = List[Int](length=len(columns), fill=Int.max)
    var corner = 0
    for p in rows:
        var diagonal = corner
        corner = Int.max
        var left = Int.max
        var i = 0
        comptime if width > 1:
            while i <= len(columns) - width:
                comptime V = SIMD[.int, width]
                var lo = _distances[width](p, columns, i)
                # SAFETY: The row owns len(columns) initialized integers. This
                # group is entirely in bounds, with no row reallocation.
                var above = costs.unsafe_ptr().unsafe_load[width=width](i)
                var prior = V(diagonal).shuffle[
                    mask=_shift_indices[width, 1]()
                ](above)
                var hi = max(lo, min(above, prior))
                # Each step clips the previous value into [lo,hi].
                # Compose the intervals by clipping both endpoints
                # of the earlier one. [0,Int.max] is the identity.
                comptime for stage in range(log2_floor(width)):
                    comptime mask = _shift_indices[width, 1 << stage]()
                    var a = V(0).shuffle[mask=mask](lo)
                    var b = V(Int.max).shuffle[mask=mask](hi)
                    var top = max(lo, min(hi, b))
                    lo = max(lo, min(hi, a))
                    hi = top
                var current = max(lo, min(V(left), hi))
                # SAFETY: overwrite only the initialized group just read.
                costs.unsafe_ptr().unsafe_store[width=width](i, current)
                diagonal = Int(above[width - 1])
                left = Int(current[width - 1])
                i += width
        while i < len(columns):
            var above = costs[i]
            var d = _squared_length(p, columns[i])
            left = max(d, min(above, min(left, diagonal)))
            costs[i] = left
            diagonal = above
            i += 1
    return costs[len(columns) - 1]


def discrete_frechet_distance[
    width: Int = 1
](a: ImmSpan[IntPoint, _], b: ImmSpan[IntPoint, _]) raises -> Float64:
    """Minimize the largest distance along a monotone vertex traversal.

    Borrow two nonempty paths unchanged. Require coordinates in ±10⁹.
    Each move advances either or both indices by one. Use O(n*m) time,
    O(min(n,m)+width) scratch and width 1, 2, 4, 8 or 16.
    """
    _validate[width](a, b)
    if len(a) < len(b):
        return sqrt(Float64(_frechet[width](b, a)))
    return sqrt(Float64(_frechet[width](a, b)))


@fieldwise_init
struct HausdorffDistance(ImplicitlyCopyable):
    """Owned squared distance and witness indices. Copy in O(1).

    Indices always refer to the first and second inputs respectively.
    When from_second is true the second vertex is the source.
    """

    var squared: Int
    var first_index: Int
    var second_index: Int
    var from_second: Bool

    def distance(self) -> Float64:
        """Round the squared value to binary64 and take its root in O(1)."""
        return sqrt(Float64(self.squared))


# Points per leaf of the index.
comptime _Leaf = 16
# Scan targets directly until this many of them per point and level of the
# index. That roughly matches the cost of building it.
comptime _Patience = 8


def _nearest[
    width: Int
](
    p: IntPoint, row: ImmSpan[IntPoint, _], var nearest: Int, enough: Int
) -> Tuple[Int, Int]:
    # Lower nearest to the least squared distance. Stop early at enough.
    # Also return the number of points tested.
    var j = 0
    comptime if width > 1:
        while j <= len(row) - width and nearest > enough:
            nearest = min(
                nearest, Int(_distances[width](p, row, j).reduce_min())
            )
            j += width
    while j < len(row) and nearest > enough:
        nearest = min(nearest, _squared_length(p, row[j]))
        j += 1
    return nearest, j


@fieldwise_init
struct _Block(ImplicitlyCopyable):
    var node: Int
    var low: Int
    var high: Int
    var bound: Int


struct _Targets(Movable):
    # A k-d tree in heap order. Halve each block at the median of its
    # wider side until at most _Leaf points remain.
    var _points: List[IntPoint]
    var _boxes: List[IntRect]
    var _pending: List[_Block]

    def __init__(out self, points: ImmSpan[IntPoint, _]) raises:
        self._points = List[IntPoint](capacity=len(points))
        self._points.extend(points)
        var nodes = 2
        var size = len(points)
        while size > _Leaf:
            size -= size // 2
            nodes *= 2
        self._boxes = List[IntRect](length=nodes, fill=IntRect(0, 0, 0, 0))
        self._pending = [_Block(1, 0, len(points), 0)]
        while self._pending:
            var block = self._pending.pop()
            var part = Span(self._points)[block.low : block.high]
            var box = IntRect(part[0].x, part[0].y, part[0].x, part[0].y)
            for p in part:
                box.left = min(box.left, p.x)
                box.right = max(box.right, p.x)
                box.bottom = min(box.bottom, p.y)
                box.top = max(box.top, p.y)
            if len(part) > _Leaf:
                var half = len(part) // 2
                if box.right - box.left >= box.top - box.bottom:
                    nth_element(part, half, lambda a, b: a.x < b.x)
                else:
                    nth_element(part, half, lambda a, b: a.y < b.y)
                var mid = block.low + half
                self._pending.append(_Block(2 * block.node, block.low, mid, 0))
                self._pending.append(
                    _Block(2 * block.node + 1, mid, block.high, 0)
                )
            self._boxes[block.node] = box^

    def nearest[width: Int](mut self, p: IntPoint, enough: Int) -> Int:
        # Least squared distance, or any distance at most enough.
        var nearest = Int.max
        self._pending.clear()
        self._pending.append(_Block(1, 0, len(self._points), 0))
        while self._pending and nearest > enough:
            var block = self._pending.pop()
            if block.bound >= nearest:
                continue
            if block.high - block.low <= _Leaf:
                nearest = _nearest[width](
                    p,
                    Span(self._points)[block.low : block.high],
                    nearest,
                    enough,
                )[0]
                continue
            var left = 2 * block.node
            var mid = block.low + (block.high - block.low) // 2
            var near = _Block(
                left, block.low, mid, _bound(self._boxes[left], p)
            )
            var far = _Block(
                left + 1, mid, block.high, _bound(self._boxes[left + 1], p)
            )
            if far.bound < near.bound:
                swap(near, far)
            self._pending.append(far)
            self._pending.append(near)
        return nearest


def _directed[
    width: Int, reverse: Bool
](
    a: ImmSpan[IntPoint, _],
    b: ImmSpan[IntPoint, _],
    var best: HausdorffDistance,
) raises -> HausdorffDistance:
    var source = -1
    var index = Optional[_Targets]()
    # A small target set never repays an index.
    var patience = Int.max
    if len(b) > _Leaf:
        patience = _Patience * len(b) * log2_floor(len(b))
    for i in range(len(a)):
        # One close vertex certifies that this source cannot improve
        # the bound. Try the diagonal and its immediate neighbors.
        var pivot = min(i, len(b) - 1)
        if _squared_length(a[i], b[pivot]) <= best.squared:
            continue
        if pivot > 0 and _squared_length(a[i], b[pivot - 1]) <= best.squared:
            continue
        if (
            pivot + 1 < len(b)
            and _squared_length(a[i], b[pivot + 1]) <= best.squared
        ):
            continue
        var nearest: Int
        if patience > 0:
            var (found, tested) = _nearest[width](
                a[i], b, Int.max, best.squared
            )
            nearest = found
            patience -= tested
        else:
            if not index:
                index = _Targets(b)
            nearest = index.value().nearest[width](a[i], best.squared)
        if nearest > best.squared:
            best.squared = nearest
            source = i
    if source < 0:
        return best
    # Only the last improvement needs its first target.
    var target = 0
    while _squared_length(a[source], b[target]) != best.squared:
        target += 1
    comptime if reverse:
        return HausdorffDistance(best.squared, target, source, True)
    else:
        return HausdorffDistance(best.squared, source, target, False)


def directed_hausdorff_distance[
    width: Int = 1
](a: ImmSpan[IntPoint, _], b: ImmSpan[IntPoint, _]) raises -> HausdorffDistance:
    """Maximize distance to the nearest vertex of b over vertices of a.

    Require nonempty borrowed paths with coordinates in ±10⁹. Keep the
    first source, then the first target on ties. No mutation. An index of
    b makes O((n+m) log(m+1)) time typical for scattered vertices. The
    worst case is O(n*m), as when all of b is equally far from a. O(m)
    scratch, none for close paths. Width is 1, 2, 4, 8 or 16.
    """
    _validate[width](a, b)
    return _directed[width, False](a, b, HausdorffDistance(-1, -1, -1, False))


def discrete_hausdorff_distance[
    width: Int = 1
](a: ImmSpan[IntPoint, _], b: ImmSpan[IntPoint, _]) raises -> HausdorffDistance:
    """Maximize the two directed distances, preferring a to b on ties.

    Use directed_hausdorff_distance's nonempty inputs and vertex ties.
    Borrow without mutation. O((n+m) log(n+m)) time is typical, O(n*m)
    the worst case, with O(n+m) scratch for width 1, 2, 4, 8 or 16.
    """
    var forward = directed_hausdorff_distance[width](a, b)
    return _directed[width, True](b, a, forward)
