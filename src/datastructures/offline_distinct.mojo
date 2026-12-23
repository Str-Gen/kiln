"""Offline distinct counts by Mo's algorithm. See docs/blue1/offline_distinct.md."""

from std.sys import size_of

comptime _Moves = SIMD[DType.uint128, 1]


@fieldwise_init
struct DistinctCounts(Copyable, Movable):
    """Own answers in request order and exact positional movement totals.

    Copy independently in O(q+1) time and space. Empty requests require
    no moves. Exclude teardown after the last nonempty window.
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


@fieldwise_init
struct _Active(Movable):
    var frequency: List[Int]
    var distinct: Int

    def add(mut self, key: Int):
        self.distinct += Int(self.frequency[key] == 0)
        self.frequency[key] += 1

    def remove(mut self, key: Int):
        self.frequency[key] -= 1
        self.distinct -= Int(self.frequency[key] == 0)


def offline_distinct[
    T: Comparable
](values: List[T], requests: List[Tuple[Int, Int]]) raises -> DistinctCounts:
    """Count ordering classes on borrowed [start,end) windows.

    Require a strict weak ordering and 0 <= start <= end <= n. Empty
    windows give zero. Reject invalid bounds or unrepresentable buffers.
    Worst-case O(1+n log(n+1)+q log(q+1)+(n+q)sqrt(n)) time,
    O(1+n+q) space for n values, q requests and O(1) comparisons.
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

    var width = _block_length(n)
    var order = List[Int](capacity=active)
    for i in range(q):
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
    var ids = _classes(values)
    var window = _Active(List[Int](length=n, fill=0), 0)
    var l = 0
    var r = 0
    for i in order:
        var a, b = requests[i]
        result.insertions += _Moves(max(0, l - a) + max(0, b - r))
        result.removals += _Moves(max(0, a - l) + max(0, r - b))
        # Expand before shrinking so even disjoint intervals are safe.
        while l > a:
            l -= 1
            window.add(ids[l])
        while r < b:
            window.add(ids[r])
            r += 1
        while l < a:
            window.remove(ids[l])
            l += 1
        while r > b:
            r -= 1
            window.remove(ids[r])
        result.counts[i] = window.distinct
    return result^
