"""Static position and value counts. See docs/blue1/merge_sort_tree.md."""

from std.bit import bit_width
from std.collections import ImmSpan
from std.sys import size_of
from .bit_rank import BitRank
from .bounds import _bound_index
from .dynamic_bitset import DynamicBitSet
from .flat_set import _set_before


struct MergeSortTree[T: Copyable & Deinitable & Comparable](
    Copyable, Movable, Sized
):
    """Own sorted keys and, per level, how each merge interleaved its halves.

    A merge-sort tree with fractional cascading: one binary search at the root
    gives a key's rank, and one bit count per level carries it to a child.
    Equivalence is defined by strict weak <. O(1+n log(n+1)) build time.
    Storage and copies take O(n) keys and O(1+n log(n+1)) bits. Queries return
    counts and never retain or copy keys.
    """

    # All keys in ascending order.
    var _keys: List[Self.T]
    # Level d splits blocks of 2^(D-d) positions, for D levels in total. A
    # block lists its positions in key order, starting at its first position.
    # A set bit marks a position in the right half.
    var _levels: List[BitRank[selectable=False]]

    def __init__(out self, values: List[Self.T]) raises:
        """Copy the live input positions. See the span overload."""
        self = Self(Span(values))

    def __init__(out self, values: ImmSpan[Self.T, _]) raises:
        """Borrow and index in O(1+n log(n+1)). Empty is valid.

        Reject unrepresentable key or position storage. Ordering must
        remain stable throughout the lifetime of the index.
        """
        var n = len(values)
        if n > Int.max // max(size_of[Self.T](), size_of[Int]()):
            raise Error("merge-sort tree too large")
        var order = List[Int](length=n, fill_with=lambda i: i)

        def earlier(a: Int, b: Int) {imm values} -> Bool:
            return values[a] < values[b]

        sort[stable=True](order, earlier)
        self._keys = List[Self.T](capacity=n)
        for position in order:
            self._keys.append(values[position].copy())
        var depth = Int(bit_width(UInt64(n - 1))) if n > 1 else 0
        self._levels = List[BitRank[selectable=False]](capacity=depth)
        var scratch = List[Int](length=n, fill=0)
        for shift in range(depth - 1, -1, -1):
            var half = 1 << shift
            var flags = DynamicBitSet(n)
            # Stable partition of every block keeps both halves in key order.
            for block in range(0, n, 2 * half):
                var left = block
                var right = block + half
                for i in range(block, min(n, block + 2 * half)):
                    var position = order[i]
                    if position & half:
                        flags.set(i)
                        scratch[right] = position
                        right += 1
                    else:
                        scratch[left] = position
                        left += 1
            self._levels.append(BitRank[selectable=False](flags^))
            swap(order, scratch)

    def __len__(self) -> Int:
        """Return the number of input positions in O(1)."""
        return len(self._keys)

    def _before(self, var first: Int, var last: Int, end: Int) raises -> Int:
        # Count positions below end among sorted ranks [first,last). Walk the
        # blocks containing end, mapping both ranks to the child each time.
        if end == 0 or first == last:
            return 0
        if end == len(self):
            return last - first
        var total = 0
        var block = 0
        var half = 1 << len(self._levels)
        for level in self._levels:
            half >>= 1
            # Earlier blocks are full, so half of their entries are set.
            var base = block // 2
            var a = level.rank(block + first) - base
            var b = level.rank(block + last) - base
            if end & half:
                # The whole left half lies below end.
                total += (last - first) - (b - a)
                block += half
                first = a
                last = b
            else:
                first -= a
                last -= b
            if first == last:
                break
        return total

    def _count[
        exact: Bool
    ](self, start: Int, end: Int, low: Self.T, high: Self.T) raises -> Int:
        if start < 0 or end < start or end > len(self):
            raise Error("invalid merge-sort tree position interval")
        if start == end:
            return 0
        var first = _bound_index(self._keys, low, _set_before[Self.T, False])
        var last = _bound_index(self._keys, high, _set_before[Self.T, exact])
        return self._before(first, last, end) - self._before(first, last, start)

    def count(
        self, start: Int, end: Int, low: Self.T, high: Self.T
    ) raises -> Int:
        """Count values in [low,high) at [start,end), O(1+log(n+1)).

        Borrow keys. Require 0 <= start <= end <= n and high not
        preceding low. Empty intervals give zero. O(1) scratch.
        """
        if high < low:
            raise Error("inverted merge-sort tree value interval")
        return self._count[False](start, end, low, high)

    def count_equal(self, start: Int, end: Int, key: Self.T) raises -> Int:
        """Count equivalents of key at [start,end), O(1+log(n+1)).

        Borrow key. Require 0 <= start <= end <= n. Empty gives zero.
        Use O(1) scratch without successor arithmetic.
        """
        return self._count[True](start, end, key, key)
