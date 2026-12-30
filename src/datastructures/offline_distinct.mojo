"""Offline distinct counts over last occurrences. See docs/blue1/offline_distinct.md."""

from std.sys import size_of
from .fenwick_tree import FenwickTree

comptime _Moves = SIMD[DType.uint128, 1]


@fieldwise_init
struct DistinctCounts(Copyable, Movable):
    """Own answers in request order and two measures of the request batch.

    The totals count the positions that would enter and leave one window
    sliding over the nonempty requests in Mo's order. They describe how the
    requests overlap, not work done here. Exclude teardown after the last
    window. Copy independently in O(q+1) time and space.
    """

    var counts: List[Int]
    var insertions: _Moves
    var removals: _Moves


def _block_length(n: Int) -> Int:
    # Floor square root for positive n, avoiding a product near Int.max.
    var lo = 1
    var hi = n
    while lo < hi:
        var mid = hi - (hi - lo) // 2
        if mid <= n // mid:
            lo = mid
        else:
            hi = mid - 1
    return lo


def _classes[T: Comparable](values: List[T]) -> List[Int]:
    var n = len(values)
    var order = List[Int](length=n, fill_with=lambda i: i)
    sort[stable=True](order, lambda i, j: values[i] < values[j])
    var ids = List[Int](length=n, fill=0)
    var group = 0
    for i in range(1, n):
        group += Int(values[order[i - 1]] < values[order[i]])
        ids[order[i]] = group
    return ids^


def _count_moves(
    requests: List[Tuple[Int, Int]], n: Int, mut result: DistinctCounts
):
    # Visit starts by blocks of about sqrt(n), alternating the direction of
    # ends, and add up endpoint distances without moving through positions.
    var width = _block_length(n)
    var order = List[Int]()
    for i in range(len(requests)):
        if requests[i][0] != requests[i][1]:
            order.append(i)

    def before(i: Int, j: Int) {imm requests, imm width} -> Bool:
        var a, b = requests[i]
        var c, d = requests[j]
        var block = a // width
        if block != c // width:
            return block < c // width
        if b == d:
            return a < c
        return b > d if block % 2 else b < d

    sort[stable=True](order, before)
    var l = 0
    var r = 0
    for i in order:
        var a, b = requests[i]
        result.insertions += _Moves(max(0, l - a) + max(0, b - r))
        result.removals += _Moves(max(0, a - l) + max(0, r - b))
        l = a
        r = b


def offline_distinct[
    T: Comparable
](values: List[T], requests: List[Tuple[Int, Int]]) raises -> DistinctCounts:
    """Count ordering classes on borrowed [start,end) windows.

    Require a strict weak ordering and 0 <= start <= end <= n. Empty
    windows give zero. Reject invalid bounds or unrepresentable buffers.
    Worst-case O(1+(n+q) log(n+q+1)) time and O(1+n+q) space for n
    values, q requests and O(1) comparisons.
    """
    var n = len(values)
    var q = len(requests)
    if max(n, q) > Int.max // size_of[Int]():
        raise Error("distinct count workspace exceeds storage")
    var active = 0
    for a, b in requests:
        if a < 0 or b < a or b > n:
            raise Error("invalid distinct count interval")
        active += Int(a != b)
    var result = DistinctCounts(List[Int](length=q, fill=0), 0, 0)
    if not active:
        return result^

    # Chain the nonempty requests that share an end.
    var heads = List[Int](length=n + 1, fill=-1)
    var links = List[Int](length=q, fill=-1)
    for i in range(q):
        var a, b = requests[i]
        if a != b:
            links[i] = heads[b]
            heads[b] = i
    # After reading end values, mark the last occurrence of every class. A
    # class occurs in [start, end) exactly if its mark is at or after start.
    var ids = _classes(values)
    var last = List[Int](length=n, fill=-1)
    var marks = FenwickTree(n)
    var distinct = 0
    for i in range(n):
        ref previous = last[ids[i]]
        if previous < 0:
            distinct += 1
        else:
            marks.add(previous, -1)
        marks.add(i, 1)
        previous = i
        var request = heads[i + 1]
        while request >= 0:
            var before = marks.prefix_sum(requests[request][0])
            result.counts[request] = distinct - Int(before)
            request = links[request]
    _count_moves(requests, n, result)
    return result^
