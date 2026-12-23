"""Ordering, selection and stable merging. See docs/ordering.md."""

from std.collections import ImmSpan, MutSpan
from std.sys import size_of
from .selection import _select


union OrderingError(Equatable, ImplicitlyCopyable, Writable):
    """Storage, count, rank request or per-stream position error."""

    case invalid_capacity()
    case count_overflow()
    case invalid_rank(Int)
    case position_count()
    case invalid_position(Int)


def _radix_pass(
    normalized: ImmSpan[UInt64, _],
    order: ImmSpan[Int, _],
    target: MutSpan[Int, _],
    p: Int,
):
    # order is a permutation of all key indices. Target has the same
    # length, is disjoint and p is in 0..7.
    var cursor = Array[Int, 256](fill=0)
    var shift = UInt64(8 * p)
    for k in normalized:
        cursor[Int((k >> shift) & 255)] += 1
    var total = 0
    for i in range(256):
        var count = cursor[i]
        cursor[i] = total
        total += count
    for index in order:
        var digit = Int((normalized[index] >> shift) & 255)
        target[cursor[digit]] = index
        cursor[digit] += 1


struct SignedRadixScratch(Movable):
    """Reusable stable sorting for signed 64-bit Int projections.

    Store only normalized keys and indices, no elements or borrows.
    Reserve 24 payload bytes per slot on the supported 64-bit targets.
    Moves cost O(1). Concurrent calls need distinct scratch objects.
    """

    var _keys: List[UInt64]
    var _order: List[Int]
    var _next: List[Int]

    def __init__(out self):
        """Begin without reserved storage in O(1)."""
        self._keys = List[UInt64]()
        self._order = List[Int]()
        self._next = List[Int]()

    def capacity(self) -> Int:
        """Largest length sortable without growing buffers. O(1)."""
        return min(
            self._keys.capacity(), self._order.capacity(), self._next.capacity()
        )

    def release(mut self):
        """Drop all three buffers, returning to zero capacity in O(1)."""
        self = Self()

    def reserve(mut self, n: Int) raises OrderingError:
        """Reserve at least n slots. Reject negative or overflowing sizes.

        O(1) if already reserved. On growth discard previous scratch data
        and allocate new buffers without copying keys or records.
        """
        comptime assert size_of[Int]() == 8
        if n < 0 or n > Int.max // 24:
            raise OrderingError.invalid_capacity()
        if n > self.capacity():
            self.release()
            self._keys.reserve(n)
            self._order.reserve(n)
            self._next.reserve(n)

    def sort[
        T: Movable
    ](
        mut self, values: MutSpan[T, _], key: Some[def(T) -> Int]
    ) raises OrderingError:
        """Stably sort ascending by signed Int. Empty and singleton do nothing.

        Check storage then project exactly once per element in input order.
        Use a nonthrowing deterministic projection. O(8(n+256)) time, O(n)
        reusable storage plus 256 counters. No record copies or escaping
        borrows. Positions can change. Invalid sizes leave input intact.
        """
        var n = len(values)
        if n < 2:
            return
        self.reserve(n)
        self._keys.clear()
        self._order.clear()
        self._next.resize(n, fill=0)
        for i in range(n):
            self._keys.append(
                UInt64(key(values[i])) ^ UInt64(0x8000000000000000)
            )
            self._order.append(i)
        for p in range(8):
            _radix_pass(self._keys, self._order, Span(self._next), p)
            swap(self._order, self._next)
        # Destination i needs source order[i]. Rotate each cycle forward,
        # marking fixed slots with their own index so they are not revisited.
        for i in range(n):
            var at = i
            while self._order[at] != i:
                var j = self._order[at]
                # SAFETY: the two disjoint live slots are in this unvisited
                # permutation cycle. Its last edge returns to i.
                values.unsafe_swap_elements(at, j)
                self._order[at] = at
                at = j
            self._order[at] = at

    def sort(mut self, values: MutSpan[Int, _]) raises OrderingError:
        """As sort(values,key) with the signed identity projection."""
        self.sort(values, lambda k: k)


@fieldwise_init
struct InversionResult(Copyable, Movable):
    """Checked inversion count and indices in stable sorted order.

    Own the indices. Copies cost O(1+n) time and space and moves O(1).
    """

    var count: UInt64
    var order: List[Int]


def count_inversions[
    T: AnyType
](
    data: ImmSpan[T, _],
    less: Some[def(T, T) -> Bool],
    *,
    limit: UInt64 = UInt64(0xFFFFFFFFFFFFFFFF),
) raises OrderingError -> InversionResult:
    """Count i<j with less(data[j],data[i]) under a strict weak ordering.

    Return zero and empty indices on empty input. Before allocation check
    the two index buffers. Reject a count above limit without wrapping
    or publishing a partial answer. No input mutation, copies or escaping
    borrows. O(1+n log(n+1)) work, O(n) indices besides the result.
    """
    var n = len(data)
    if n > Int.max // (2 * size_of[Int]()):
        raise OrderingError.invalid_capacity()
    var order = List[Int](capacity=n)
    for i in range(n):
        order.append(i)
    var scratch = List[Int](length=n, fill=0)
    var total = UInt64(0)
    var width = 1
    while width < n:
        for start in range(0, n, 2 * width):
            var middle = min(start + width, n)
            var stop = min(start + 2 * width, n)
            var left = start
            var right = middle
            for pos in range(start, stop):
                if left == middle or (
                    right < stop and less(data[order[right]], data[order[left]])
                ):
                    var increment = UInt64(middle - left)
                    if increment > limit - total:
                        raise OrderingError.count_overflow()
                    total += increment
                    scratch[pos] = order[right]
                    right += 1
                else:
                    scratch[pos] = order[left]
                    left += 1
        swap(scratch, order)
        width *= 2
    return InversionResult(total, order^)


def count_inversions[
    T: Comparable
](
    data: ImmSpan[T, _], *, limit: UInt64 = UInt64(0xFFFFFFFFFFFFFFFF)
) raises OrderingError -> InversionResult:
    """As count_inversions(data,less,limit=limit), with ascending <."""
    return count_inversions(data, lambda a, b: a < b, limit=limit)


def _multi(
    order: MutSpan[Int, _],
    base: Int,
    ranks: ImmSpan[Int, _],
    before: Some[def(Int, Int) -> Bool],
):
    if not ranks:
        return
    var mid = len(ranks) // 2
    var k = ranks[mid] - base
    # Reuse the scalar selection budget. Beyond four scans of this
    # interval the selector switches to deterministic groups of five.
    _select(order, k, before, 4 * len(order))
    _multi(order[:k], base, ranks[:mid], before)
    _multi(order[k + 1 :], base + k + 1, ranks[mid + 1 :], before)


def select_rank_indices[
    T: AnyType
](
    data: ImmSpan[T, _], ranks: ImmSpan[Int, _], less: Some[def(T, T) -> Bool]
) raises OrderingError -> List[Int]:
    """Own original indices at the requested zero-based stable ranks.

    Require strict weak ordering. Resolve ties by original index. Preserve
    order and repetitions of requests. Check every rank before comparing.
    Empty requests return empty, even for empty data. Neither input changes,
    no elements are copied and no borrow escapes. For n elements, q queries
    and u distinct ranks take O(1+q log(q+1)+n log(u+1)) worst-case work
    and O(n+q) storage, including the result.
    """
    if not ranks:
        return List[Int]()
    for i in range(len(ranks)):
        if ranks[i] < 0 or ranks[i] >= len(data):
            raise OrderingError.invalid_rank(i)
    if len(data) > Int.max // size_of[Int]():
        raise OrderingError.invalid_capacity()
    var unique = List[Int](capacity=len(ranks))
    unique.extend(ranks)
    sort[stable=True](unique)
    var count = 1
    for i in range(1, len(unique)):
        if unique[i] != unique[count - 1]:
            unique[count] = unique[i]
            count += 1
    var order = List[Int](capacity=len(data))
    for i in range(len(data)):
        order.append(i)

    def before(i: Int, j: Int) {data, less} -> Bool:
        if less(data[i], data[j]):
            return True
        return not less(data[j], data[i]) and i < j

    _multi(Span(order), 0, unique[:count], before)
    for i in range(len(ranks)):
        unique[i] = order[ranks[i]]
    return unique^


def select_rank_indices[
    T: Comparable
](data: ImmSpan[T, _], ranks: ImmSpan[Int, _]) raises OrderingError -> List[
    Int
]:
    """As select_rank_indices(data,ranks,less), using ascending <."""
    return select_rank_indices(data, ranks, lambda a, b: a < b)


def _sift_stream(
    mut heap: List[Int], var parent: Int, before: Some[def(Int, Int) -> Bool]
):
    while parent < len(heap) // 2:
        var child = parent * 2 + 1
        if child + 1 < len(heap) and before(heap[child + 1], heap[child]):
            child += 1
        if not before(heap[child], heap[parent]):
            return
        # Both positions are different and below len(heap).
        Span(heap).unsafe_swap_elements(parent, child)
        parent = child


def merge_sorted_streams[
    T: Movable & Deinitable
](
    streams: ImmSpan[List[T], _],
    positions: MutSpan[Int, _],
    emit: Some[def(T, Int, Int) -> Bool],
    less: Some[def(T, T) -> Bool],
) raises OrderingError -> Bool:
    """Merge sorted suffixes stably by value, source index and local index.

    Supply a strict weak ordering and one next position per sorted stream
    in [0,length]. Validate all cursors before callbacks or updates. Offer
    (borrowed value, source, index). True accepts and advances that cursor.
    False stops with this item unconsumed and returns False. Reuse the
    positions to resume. Complete and empty merges return True.
    No element copies, mutation or retained borrows. For k inputs and
    m offers take O(1+k+m log(k+1)) work plus callback time and O(k)
    temporary storage. Stop without scanning the remaining suffixes.
    """
    var k = len(streams)
    if len(positions) != k:
        raise OrderingError.position_count()
    var heap = List[Int](capacity=k)
    for i in range(k):
        if positions[i] < 0 or positions[i] > len(streams[i]):
            raise OrderingError.invalid_position(i)
        if positions[i] < len(streams[i]):
            heap.append(i)

    def before(a: Int, b: Int) {streams, positions, less} -> Bool:
        ref x = streams[a][positions[a]]
        ref y = streams[b][positions[b]]
        if less(x, y):
            return True
        return not less(y, x) and a < b

    for i in range(len(heap) // 2 - 1, -1, -1):
        _sift_stream(heap, i, before)
    while heap:
        var source = heap[0]
        var at = positions[source]
        if not emit(streams[source][at], source, at):
            return False
        positions[source] = at + 1
        if at + 1 == len(streams[source]):
            var last = heap.pop()
            if not heap:
                break
            heap[0] = last
        _sift_stream(heap, 0, before)
    return True


def merge_sorted_streams[
    T: Movable & Deinitable & Comparable
](
    streams: ImmSpan[List[T], _],
    positions: MutSpan[Int, _],
    emit: Some[def(T, Int, Int) -> Bool],
) raises OrderingError -> Bool:
    """As merge_sorted_streams(streams,positions,emit,less), using <."""
    return merge_sorted_streams(streams, positions, emit, lambda a, b: a < b)
