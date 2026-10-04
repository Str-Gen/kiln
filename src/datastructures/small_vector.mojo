"""Owning contiguous vector with compile-time inline capacity."""

from std.memory import MaybeUninit, unsafe_destroy_n
from std.sys import size_of


struct SmallVector[T: Movable & Deinitable, N: Int](
    Copyable where conforms_to(T, Copyable), Movable, Sized
):
    """Own up to N values inline, spilling permanently on capacity growth.

    N must be nonnegative. No default construction of T is required. Storage
    is O(N+C+1), where C is retained heap capacity (zero before spill).
    Bounds assume constant-cost element lifecycle operations. See
    docs/small-vector.md for invariants and reference invalidation.
    """

    var _inline: MaybeUninit[Array[Self.T, Self.N]]
    var _inline_len: Int
    var _heap: List[Self.T]
    var _spilled: Bool

    def __init__(out self):
        """O(1): create empty inline storage without allocating, even for N=0.
        """
        comptime assert Self.N >= 0, "inline capacity must be nonnegative"
        self._inline = {}
        self._inline_len = 0
        self._heap = List[Self.T]()
        self._spilled = False

    def __init__(out self, *, deinit move: Self):
        """Consume source: O(n) inline element moves; O(1) after spill.

        All source references are invalidated. The consumed source is unusable.
        """
        self._inline = {}
        self._inline_len = move._inline_len
        self._spilled = move._spilled
        self._heap = move._heap^
        for i in range(self._inline_len):
            self._inline.unsafe_ptr().unsafe_bitcast[Self.T]().unsafe_offset(
                i
            ).unsafe_write_move_from(
                move._inline.unsafe_ptr()
                .unsafe_bitcast[Self.T]()
                .unsafe_offset(i)
            )
        move._inline^.unsafe_forget()

    def __init__(out self, *, copy: Self) where conforms_to(Self.T, Copyable):
        """O(n) element copies; preserve inline/spilled mode and capacity.

        Copies are independent to the extent T.copy() is independent.
        """
        self._inline = {}
        self._inline_len = copy._inline_len
        self._spilled = copy._spilled
        self._heap = copy._heap.copy()
        for i in range(self._inline_len):
            self._inline.unsafe_ptr().unsafe_bitcast[Self.T]().unsafe_offset(
                i
            ).unsafe_write(
                copy._inline.unsafe_ptr()
                .unsafe_bitcast[Self.T]()[unsafe_offset=i]
                .copy()
            )

    def __deinit__(deinit self):
        """O(n): destroy each live value once; release any heap allocation."""
        unsafe_destroy_n(
            self._inline.unsafe_ptr().unsafe_bitcast[Self.T](),
            self._inline_len,
        )
        self._inline^.unsafe_forget()

    def __len__(self) -> Int:
        """O(1): live count, zero for empty vectors."""
        return len(self._heap) if self._spilled else self._inline_len

    def capacity(self) -> Int:
        """O(1): number of values accommodated without reallocation."""
        return self._heap.capacity() if self._spilled else Self.N

    def is_inline(self) -> Bool:
        """O(1): whether values use inline storage (including empty N=0)."""
        return not self._spilled

    def __getitem__(ref self, index: Int) raises -> ref[self] Self.T:
        """O(1): borrow element; require 0 <= index < len, otherwise raise.

        Mutable receivers permit element mutation. Negative indexing is rejected.
        Borrow is invalidated by growth, destruction, clear, or owner movement;
        pop invalidates only the removed element. See the contract for details.
        """
        if index < 0 or index >= len(self):
            raise Error("SmallVector index out of range")
        if self._spilled:
            return self._heap.unsafe_ptr().unsafe_origin_cast[
                origin_of(self)
            ]()[unsafe_offset=index]
        return (
            self._inline.unsafe_ptr()
            .unsafe_bitcast[Self.T]()
            .unsafe_origin_cast[origin_of(self)]()[unsafe_offset=index]
        )

    def reserve(mut self, capacity: Int) raises:
        """Ensure capacity >= request; reject negative/oversized requests.

        O(1) if already sufficient; otherwise O(n) moves and O(request) space.
        Growth invalidates all element references. Never shrinks or moves back
        inline. Invalid requests raise before mutation; allocation failure uses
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
            for i in range(self._inline_len):
                self._heap.append(
                    self._inline.unsafe_ptr()
                    .unsafe_bitcast[Self.T]()
                    .unsafe_offset(i)
                    .unsafe_take_pointee()
                )
            self._inline_len = 0
            self._spilled = True

    def append(mut self, var value: Self.T) raises:
        """Consume value; amortized O(1), O(n) worst-case on geometric growth.

        Existing references survive only if capacity is unchanged. Full size
        limit raises before vector mutation, but the argument is consumed.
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
            self._inline.unsafe_ptr().unsafe_bitcast[Self.T]().unsafe_offset(
                self._inline_len
            ).unsafe_write(value^)
            self._inline_len += 1

    def pop(mut self) raises -> Self.T:
        """O(1): transfer last value out; empty raises without mutation.

        Retain capacity and storage mode; invalidate only the removed reference.
        """
        if len(self) == 0:
            raise Error("SmallVector is empty")
        if self._spilled:
            return self._heap.pop()
        self._inline_len -= 1
        return (
            self._inline.unsafe_ptr()
            .unsafe_bitcast[Self.T]()
            .unsafe_offset(self._inline_len)
            .unsafe_take_pointee()
        )

    def clear(mut self):
        """O(n): destroy live values, invalidate references, retain capacity."""
        if self._spilled:
            self._heap.clear()
        else:
            unsafe_destroy_n(
                self._inline.unsafe_ptr().unsafe_bitcast[Self.T](),
                self._inline_len,
            )
            self._inline_len = 0
