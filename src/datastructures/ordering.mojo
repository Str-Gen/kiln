"""Ordering, selection and stable merging. See docs/ordering.md."""

from std.collections import ImmSpan, MutSpan
from std.sys import size_of


union OrderingError(Equatable, ImplicitlyCopyable, Writable):
    """Unrepresentable capacity or inversion count above the supplied limit."""

    case invalid_capacity()
    case count_overflow()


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
