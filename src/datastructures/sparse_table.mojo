"""Immutable overlapping sparse table for idempotent ordered aggregates."""
from std.collections import ImmSpan, Span
from .segment_tree import IdempotentMonoid
from std.sys import size_of


struct SparseTable[M: IdempotentMonoid](Copyable, Movable, Sized):
    """Owning snapshot with O(1) queries and O(n log(n+1)) build/storage.

    Associativity, identity and idempotence are required; commutativity is not.
    Copies and destruction cost O(n log(n+1)); move O(1). Policy/value costs
    are additional. Input and results have independent copy semantics.
    No mutation API or escaping references; snapshots survive source changes.
    """

    var _rows: List[List[Self.M.Value]]
    var _logs: List[Int]
    var _size: Int

    def __init__(out self, values: List[Self.M.Value]) raises:
        """Borrow a list and build in O(1+n log(n+1)); empty supported."""
        self = Self(Span(values))

    def __init__(out self, values: ImmSpan[Self.M.Value, _]) raises:
        """Borrow/copy input; empty supported. Reject unrepresentable storage.
        """
        self._size = len(values)
        comptime MAX_INT = ((1 << (size_of[Int]() * 8 - 2)) - 1) * 2 + 1
        if self._size >= MAX_INT // size_of[Int]():
            raise Error("sparse table is too large")
        self._logs = List[Int](length=self._size + 1, fill=0)
        for i in range(2, self._size + 1):
            self._logs[i] = self._logs[i // 2] + 1
        self._rows = List[List[Self.M.Value]]()
        if self._size == 0:
            return
        comptime if size_of[Self.M.Value]() > 0:
            if self._size > MAX_INT // size_of[Self.M.Value]():
                raise Error("sparse table row is too large")
        # Copy live values only: List.copy() retains an arbitrarily large
        # source capacity, which would violate this snapshot's storage bound.
        var first = List[Self.M.Value](capacity=self._size)
        first.extend(values)
        self._rows.append(first^)
        var width = 2
        for level in range(1, self._logs[self._size] + 1):
            var count = self._size - width + 1
            var row = List[Self.M.Value](capacity=count)
            for i in range(count):
                row.append(
                    Self.M.combine(
                        self._rows[level - 1][i],
                        self._rows[level - 1][i + width // 2],
                    )
                )
            self._rows.append(row^)
            if level < self._logs[self._size]:
                width *= 2

    def __len__(self) -> Int:
        """Return snapshot length in O(1)."""
        return self._size

    def query(self, start: Int, end: Int) raises -> Self.M.Value:
        """O(1) aggregate of [start,end); empty returns identity.

        Require 0 <= start <= end <= n, else Error. Return owned value;
        no mutation. Two overlapping blocks preserve left-to-right order.
        """
        if start < 0 or end < start or end > self._size:
            raise Error("invalid sparse table range")
        if start == end:
            return Self.M.identity()
        var level = self._logs[end - start]
        var width = 1 << level
        return Self.M.combine(
            self._rows[level][start], self._rows[level][end - width]
        )
