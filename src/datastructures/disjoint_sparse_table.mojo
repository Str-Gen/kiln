"""Constant-time ordered range folds. See docs/blue1/disjoint_sparse_table.md."""

from std.bit import bit_width
from std.collections import ImmSpan
from std.sys import size_of
from .monoid import Monoid


struct DisjointSparseTable[M: Monoid](Copyable, Movable, Sized):
    """Own disjoint suffix and prefix folds for a fixed snapshot.

    O(1+n log(n+1)) build, storage and independent copy, O(1) query.
    Bounds count aggregate slots and policy calls, excluding their costs.
    Associativity and identity are required. No mutation or escaping views.
    """

    var _rows: List[List[Self.M.Value]]
    var _size: Int

    def __init__(out self, values: List[Self.M.Value]) raises:
        """Borrow and copy live values only. See the span overload."""
        self = Self(Span(values))

    def __init__(out self, values: ImmSpan[Self.M.Value, _]) raises:
        """Snapshot in O(1+n log(n+1)). Empty is valid. Check storage bytes."""
        var n = len(values)
        self._size = n
        var rows = List[List[Self.M.Value]]()
        if n:
            var levels = max(1, Int(bit_width(UInt64(n - 1))))
            comptime if size_of[Self.M.Value]() > 0:
                if n > Int.max // size_of[Self.M.Value]() // levels:
                    raise Error("disjoint sparse table too large")
            rows.reserve(levels)
            # At level zero each half contains just the element itself.
            var first = List[Self.M.Value](capacity=n)
            first.extend(values)
            rows.append(first^)
            for level in range(1, levels):
                var half = 1 << level
                var row = List[Self.M.Value](length=n, fill=Self.M.identity())
                var lo = 0
                while lo < n:
                    var mid = lo + min(half, n - lo)
                    var hi = mid + min(half, n - mid)
                    row[mid - 1] = values[mid - 1].copy()
                    for i in range(mid - 2, lo - 1, -1):
                        row[i] = Self.M.combine(values[i], row[i + 1])
                    if mid < hi:
                        row[mid] = values[mid].copy()
                        for i in range(mid + 1, hi):
                            row[i] = Self.M.combine(row[i - 1], values[i])
                    lo = hi
                rows.append(row^)
        self._rows = rows^

    def __len__(self) -> Int:
        """Read the fixed size in O(1), including zero."""
        return self._size

    def query(self, start: Int, end: Int) raises -> Self.M.Value:
        """Own the ordered aggregate of [start,end) in O(1) policy calls.

        Require 0 <= start <= end <= n. Empty gives identity.
        """
        if start < 0 or end < start or end > self._size:
            raise Error("invalid disjoint sparse table interval")
        if start == end:
            return Self.M.identity()
        if start == end - 1:
            return self._rows[0][start].copy()
        # The highest differing bit identifies the unique separating
        # midpoint. The left suffix and right prefix meet there.
        var level = Int(bit_width(UInt64(start ^ (end - 1)))) - 1
        ref row = self._rows[level]
        return Self.M.combine(row[start], row[end - 1])
