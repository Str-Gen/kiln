"""Static position and value counts. See docs/blue1/merge_sort_tree.md."""

from std.bit import bit_width
from std.collections import ImmSpan
from std.sys import size_of
from .flat_set import _set_before
from .bounds import _bound_index


def _merge[
    T: Copyable & Deinitable & Comparable
](a: List[T], b: List[T]) -> List[T]:
    var row = List[T](capacity=len(a) + len(b))
    var i = 0
    var j = 0
    while i < len(a) or j < len(b):
        if j == len(b) or (i < len(a) and not (b[j] < a[i])):
            row.append(a[i].copy())
            i += 1
        else:
            row.append(b[j].copy())
            j += 1
    return row^


struct MergeSortTree[T: Copyable & Deinitable & Comparable](
    Copyable, Movable, Sized
):
    """Own sorted node multisets, with equivalence defined by strict weak <.

    O(1+n log(n+1)) build, storage and independent copy with constant-cost
    values. Queries return counts and never retain or copy keys.
    """

    var _nodes: List[List[Self.T]]
    var _size: Int

    def __init__(out self, values: List[Self.T]) raises:
        """Copy the live input positions. See the span overload."""
        self = Self(Span(values))

    def __init__(out self, values: ImmSpan[Self.T, _]) raises:
        """Borrow and index in O(1+n log(n+1)). Empty is valid.

        Reject unrepresentable header or key storage. Ordering must
        remain stable throughout the lifetime of the index.
        """
        var n = len(values)
        if n > Int.max // size_of[List[Self.T]]() // 2:
            raise Error("merge-sort tree too large")
        comptime if size_of[Self.T]() > 0:
            if n:
                var levels = Int(bit_width(UInt64(2 * n - 1)))
                if n > Int.max // size_of[Self.T]() // levels:
                    raise Error("merge-sort tree key storage too large")
        var rows = List[List[Self.T]](capacity=2 * n)
        for _ in range(n):
            rows.append(List[Self.T]())
        for x in values:
            var leaf = List[Self.T](capacity=1)
            leaf.append(x.copy())
            rows.append(leaf^)
        for i in range(n - 1, 0, -1):
            rows[i] = _merge(rows[2 * i], rows[2 * i + 1])
        self._nodes = rows^
        self._size = n

    def __len__(self) -> Int:
        """Return the number of input positions in O(1)."""
        return self._size

    def _within[exact: Bool](self, node: Int, low: Self.T, high: Self.T) -> Int:
        ref row = self._nodes[node]
        var first = _bound_index(row, low, _set_before[Self.T, False])
        var last = _bound_index(row, high, _set_before[Self.T, exact])
        return last - first

    def _count[
        exact: Bool
    ](self, start: Int, end: Int, low: Self.T, high: Self.T) raises -> Int:
        if start < 0 or end < start or end > self._size:
            raise Error("invalid merge-sort tree position interval")
        var l = self._size + start
        var r = self._size + end
        var total = 0
        while l < r:
            if l % 2:
                total += self._within[exact](l, low, high)
                l += 1
            if r % 2:
                r -= 1
                total += self._within[exact](r, low, high)
            l //= 2
            r //= 2
        return total

    def count(
        self, start: Int, end: Int, low: Self.T, high: Self.T
    ) raises -> Int:
        """Count values in [low,high) at [start,end), O(1+log²(n+1)).

        Borrow keys. Require 0 <= start <= end <= n and high not
        preceding low. Empty intervals give zero. O(1) scratch.
        """
        if high < low:
            raise Error("inverted merge-sort tree value interval")
        return self._count[False](start, end, low, high)

    def count_equal(self, start: Int, end: Int, key: Self.T) raises -> Int:
        """Count equivalents of key at [start,end), O(1+log²(n+1)).

        Borrow key. Require 0 <= start <= end <= n. Empty gives zero.
        Use O(1) scratch without successor arithmetic.
        """
        return self._count[True](start, end, key, key)
