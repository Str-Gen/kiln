"""Exact discrete planar distance decisions with a final rounded square root."""

from std.bit import log2_floor
from .scan import _shift_indices
from std.collections import ImmSpan
from std.math import sqrt
from .convex_hull import IntPoint
from .segment_projection import _squared_length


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


def _directed[
    width: Int, reverse: Bool
](
    a: ImmSpan[IntPoint, _],
    b: ImmSpan[IntPoint, _],
    var best: HausdorffDistance,
) -> HausdorffDistance:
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
        var nearest = Int.max
        var at = -1
        var j = 0
        comptime if width > 1:
            while j <= len(b) - width and nearest > best.squared:
                var block = _distances[width](a[i], b, j)
                var d = Int(block.reduce_min())
                if d < nearest:
                    nearest = d
                    var lane = 0
                    while Int(block[lane]) != d:
                        lane += 1
                    at = j + lane
                j += width
        while j < len(b) and nearest > best.squared:
            var d = _squared_length(a[i], b[j])
            if d < nearest:
                nearest = d
                at = j
            j += 1
        if nearest > best.squared:
            comptime if reverse:
                best = HausdorffDistance(nearest, at, i, True)
            else:
                best = HausdorffDistance(nearest, i, at, False)
    return best


def directed_hausdorff_distance[
    width: Int = 1
](a: ImmSpan[IntPoint, _], b: ImmSpan[IntPoint, _]) raises -> HausdorffDistance:
    """Maximize distance to the nearest vertex of b over vertices of a.

    Require nonempty borrowed paths with coordinates in ±10⁹. Keep the
    first source, then the first target on ties. No mutation. O(n*m)
    worst-case time, O(width) scratch. Width is 1, 2, 4, 8 or 16.
    """
    _validate[width](a, b)
    return _directed[width, False](a, b, HausdorffDistance(-1, -1, -1, False))


def discrete_hausdorff_distance[
    width: Int = 1
](a: ImmSpan[IntPoint, _], b: ImmSpan[IntPoint, _]) raises -> HausdorffDistance:
    """Maximize the two directed distances, preferring a to b on ties.

    Use directed_hausdorff_distance's nonempty inputs and vertex ties.
    Borrow without mutation. O(n*m) worst-case time, O(width) scratch
    for width 1, 2, 4, 8 or 16.
    """
    var forward = directed_hausdorff_distance[width](a, b)
    return _directed[width, True](b, a, forward)
