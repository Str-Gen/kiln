"""Owning contiguous vector with compile-time inline capacity."""

from std.sys import size_of
from .static_vector import StaticVector


struct SmallVector[T: Movable & Deinitable, N: Int](
    Copyable where conforms_to(T, Copyable), Movable, Sized
):
    """Own up to N values inline, spilling permanently on capacity growth.

    N must be nonnegative. No default construction of T is required. Storage
    is O(N+C+1), where C is retained heap capacity (zero before spill).
    Bounds assume constant-cost element lifecycle operations. See
    docs/small-vector.md for invariants and reference invalidation.
    """

    var _inline: StaticVector[Self.T, Self.N]
    var _heap: List[Self.T]
    var _spilled: Bool

    def __init__(out self):
        """O(1): create empty inline storage without allocating, even for N=0.
        """
        self._inline = StaticVector[Self.T, Self.N]()
        self._heap = List[Self.T]()
        self._spilled = False

    def __len__(self) -> Int:
        """O(1): live count, zero for empty vectors."""
        return len(self._heap) if self._spilled else len(self._inline)

    def capacity(self) -> Int:
        """O(1): number of values accommodated without reallocation."""
        return self._heap.capacity() if self._spilled else Self.N

    def is_inline(self) -> Bool:
        """O(1): whether values use inline storage (including empty N=0)."""
        return not self._spilled

    def __getitem__(
        ref self, index: Int
    ) raises -> ref[self._inline[0], self._heap[0]] Self.T:
        """O(1): borrow an element; require 0 <= index < len, otherwise raise.

        Mutable receivers permit element mutation. Finish using the borrow
        before mutating, moving, or destroying the owner.
        """
        if index < 0 or index >= len(self):
            raise Error("SmallVector index out of range")
        if self._spilled:
            return self._heap[index]
        return self._inline[index]

    def reserve(mut self, capacity: Int) raises:
        """Ensure capacity >= request; reject negative/oversized requests.

        O(1) if already sufficient; otherwise O(n) moves and O(request) space.
        End element borrows before reserving. Never shrinks or moves back
        inline. Invalid requests raise before mutation. Allocation failure uses
        stdlib allocation behavior.
        """
        comptime MAX_INT = ((1 << (size_of[Int]() * 8 - 2)) - 1) * 2 + 1
        comptime MAX_CAPACITY = MAX_INT // max(1, size_of[Self.T]())
        if capacity < 0 or capacity > MAX_CAPACITY:
            raise Error("invalid SmallVector capacity")
        if capacity <= self.capacity():
            return
        self._heap.reserve(capacity)
        if not self._spilled:
            self._inline._move_to(self._heap)
            self._spilled = True

    def append(mut self, var value: Self.T) raises:
        """Consume value; amortized O(1), O(n) worst-case on geometric growth.

        End element borrows before appending. The full size limit raises before
        vector mutation, but the argument is consumed.
        """
        if len(self) == self.capacity():
            comptime MAX_INT = ((1 << (size_of[Int]() * 8 - 2)) - 1) * 2 + 1
            comptime MAX_CAPACITY = MAX_INT // max(1, size_of[Self.T]())
            var old = self.capacity()
            if old >= MAX_CAPACITY:
                raise Error("SmallVector is too large")
            var target = MAX_CAPACITY if old > MAX_CAPACITY // 2 else max(
                1, old * 2
            )
            self.reserve(target)
        if self._spilled:
            self._heap.append(value^)
        else:
            self._inline.append(value^)

    def pop(mut self) raises -> Self.T:
        """O(1): transfer last value out; empty raises without mutation.

        Retain capacity and storage mode. End element borrows before popping.
        """
        if len(self) == 0:
            raise Error("SmallVector is empty")
        if self._spilled:
            return self._heap.pop()
        return self._inline.pop()

    def clear(mut self):
        """O(n): destroy live values, invalidate references, retain capacity."""
        if self._spilled:
            self._heap.clear()
        else:
            self._inline.clear()
