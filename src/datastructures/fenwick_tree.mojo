"""Scalar Fenwick tree; see docs/fenwick-tree.md for invariants and numeric laws."""
from std.collections import ImmSpan, Span
from std.sys import size_of


struct FenwickTree[dtype: DType = DType.int64](Copyable, Movable, Sized):
    """Own fixed-size integer sums. Indices are zero-based, ranges half-open.

    Supports int8/int16/int32/int64, with wrapping arithmetic modulo 2**bits.
    Queries return values, never references. Copy owns independent O(n) storage.
    No internal synchronization; allocation failures follow stdlib List behavior.
    """

    comptime Value = SIMD[Self.dtype, 1]
    var _tree: List[Self.Value]

    def __init__(out self, count: Int = 0) raises:
        """Create count zeros in O(n). Reject negative or oversized storage."""
        comptime assert Self.dtype in (
            DType.int8,
            DType.int16,
            DType.int32,
            DType.int64,
        ), "signed integer dtype required"
        if count < 0 or count > Int.max // size_of[Self.Value]():
            raise Error("invalid Fenwick tree size")
        self._tree = List[Self.Value](capacity=count)
        for _ in range(count):
            self._tree.append(0)

    def __init__(out self, values: List[Self.Value]):
        """Borrow and copy live list values in O(n), including empty input."""
        self = Self(Span(values))

    def __init__(out self, values: ImmSpan[Self.Value, _]):
        """Copy values and build in O(n) time/space, including empty input."""
        comptime assert Self.dtype in (
            DType.int8,
            DType.int16,
            DType.int32,
            DType.int64,
        ), "signed integer dtype required"
        self._tree = List[Self.Value](capacity=len(values))
        self._tree.extend(values)
        self._build()

    def _build(mut self):
        for i in range(len(self)):
            var parent = i | (i + 1)
            if parent < len(self):
                self._tree[parent] += self._tree[i]

    def __len__(self) -> Int:
        """Return fixed value count in O(1), zero for an empty tree."""
        return len(self._tree)

    def _check_index(self, index: Int) raises:
        if index < 0 or index >= len(self):
            raise Error("index out of range")

    def add(mut self, index: Int, delta: Self.Value) raises:
        """Add delta at index in O(log(n+1)); invalid index raises before mutation.
        """
        self._check_index(index)
        var i = index
        while i < len(self):
            self._tree[i] += delta
            i = i | (i + 1)

    def prefix_sum(self, end: Int) raises -> Self.Value:
        """Sum [0,end) in O(log(n+1)); require 0<=end<=n; end=0 returns zero."""
        if end < 0 or end > len(self):
            raise Error("prefix end out of range")
        var total = Self.Value(0)
        var i = end
        while i > 0:
            total += self._tree[i - 1]
            i &= i - 1
        return total

    def range_sum(self, start: Int, end: Int) raises -> Self.Value:
        """Sum [start,end) in O(log(n+1)); require 0<=start<=end<=n.

        Empty ranges return zero; invalid bounds raise without mutation.
        """
        if start < 0 or start > end or end > len(self):
            raise Error("range out of bounds")
        return self.prefix_sum(end) - self.prefix_sum(start)

    def get(self, index: Int) raises -> Self.Value:
        """Return value at index in O(log(n+1)); invalid index raises."""
        self._check_index(index)
        return self.range_sum(index, index + 1)

    def set(mut self, index: Int, value: Self.Value) raises:
        """Replace value in O(log(n+1)); invalid index raises before mutation.
        """
        var delta = value - self.get(index)
        self.add(index, delta)

    def reset(mut self, value: Self.Value = 0):
        """Set all values to value in O(n), preserving size; empty is a no-op.

        Mutates existing storage without allocating or exposing references.
        """
        for i in range(len(self)):
            self._tree[i] = value
        self._build()

    def to_list(self) -> List[Self.Value]:
        """Return an independent O(n) snapshot in O(n); empty returns []."""
        var values = self._tree.copy()
        var i = len(self)
        while i > 0:
            i -= 1
            var parent = i | (i + 1)
            if parent < len(self):
                values[parent] -= values[i]
        return values^
