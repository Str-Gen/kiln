"""Whole-element alignment, checked layouts and reusable typed storage."""
from std.collections import Span
from std.sys import size_of
from std.memory import Alignment, Allocation, Layout, alloc, dealloc
from .alignment import AlignmentError, checked_layout, typed_alignment


@fieldwise_init
struct AlignedWindow(ImplicitlyCopyable):
    """Element counts for a scalar prefix, whole groups and trailing suffix."""

    var prefix: Int
    var body: Int
    var suffix: Int


def _stride_factor(stride: Int, period: Int) -> UInt:
    # Called at compile time. Correct one more low bit each step.
    var step = UInt(stride)
    var factor = UInt(1)
    var bit = UInt(2)
    while bit < UInt(period):
        if (step * factor) & bit:
            factor += bit
        bit <<= 1
    return factor


@inline(.always)
def alignment_window[
    T: AnyType, mut: Bool, //, minimum: Int, o: Origin[mut=mut]
](data: Span[T, o]) -> AlignedWindow:
    """Find the first aligned element and longest complete groups in O(1).

    Do not read the data. Use the full length as prefix if no element
    starts aligned. The three counts always sum to the input length.
    """
    comptime stride = size_of[T]()
    comptime assert stride > 0, "elements must occupy storage"
    comptime a = typed_alignment[T, minimum]()
    comptime g = min(a, stride & -stride)
    comptime period = a // g
    var n = len(data)
    var residue = Int(data.unsafe_ptr()) & (a - 1)
    if residue & (g - 1):
        return AlignedWindow(n, 0, 0)
    comptime if period == 1:
        return AlignedWindow(0, n, 0)
    else:
        comptime factor = _stride_factor(stride // g, period)
        var head = Int(
            ((UInt(0) - UInt(residue // g)) * factor) & UInt(period - 1)
        )
        if head >= n:
            return AlignedWindow(n, 0, 0)
        var tail = (n - head) & (period - 1)
        return AlignedWindow(head, n - head - tail, tail)


enum ScratchGrowth(Equatable, ImplicitlyCopyable, Writable):
    """Grow exactly to the request or at least double when possible."""

    case exact
    case geometric


struct AlignedScratch[T: Movable & Deinitable, minimum: Int = 64](
    Movable, Sized
):
    """Own aligned slots, with exactly the first len(self) initialized.

    End borrows before length changes or moving the owner. See
    docs/aligned-scratch.md for costs, ownership and errors.
    """

    comptime _align = Alignment.of_bytes[
        typed_alignment[Self.T, Self.minimum]()
    ]()
    var _storage: Allocation[Self.T, alignment=Self._align]
    var _length: Int

    def __init__(out self, capacity: Int) raises AlignmentError:
        """Check size and allocate empty storage without constructing values."""
        self._storage = alloc(checked_layout[Self.T, Self.minimum](capacity))
        self._length = 0

    def __deinit__(deinit self):
        self.clear()
        dealloc(self._storage^)

    def __len__(self) -> Int:
        """Count live elements in O(1)."""
        return self._length

    def capacity(self) -> Int:
        """Count all allocated slots in O(1)."""
        return len(self._storage)

    def remaining(self) -> Int:
        """Count unused slots in O(1)."""
        return self.capacity() - self._length

    def span(ref self) -> Span[Self.T, origin_of(self._storage.storage()[0])]:
        """Borrow the initialized prefix with matching mutability in O(1)."""
        # SAFETY: every write advances the live boundary by exactly one.
        return self._storage.storage()[: self._length].unsafe_assume_init()

    def append(mut self, var value: Self.T) raises AlignmentError:
        """Consume a value, raising no_space when full. O(1) plus the move."""
        if not self.remaining():
            raise AlignmentError.no_space
        # SAFETY: the next slot exists and is outside the live prefix.
        self._storage.storage()[self._length].unsafe_write(value^)
        self._length += 1

    def extend(
        mut self, count: Int, *, init_with: Some[def(Int) raises -> Self.T]
    ) raises:
        """Append count values by absolute index, rolling back on error.

        Check room before the first call. O(1 + count) plus callbacks
        and any destructor costs. Zero count makes no calls.
        """
        if count < 0:
            raise AlignmentError.negative
        if count > self.remaining():
            raise AlignmentError.no_space
        var start = self._length
        try:
            var slots = self._storage.storage()
            for i in range(start, start + count):
                # SAFETY: each index is fresh. A failing initializer
                # leaves the length unchanged for the current slot.
                slots[i].unsafe_write(init_with(i))
                self._length += 1
        except e:
            self._discard(start)
            raise e^

    def _discard(mut self, first: Int):
        # SAFETY: 0 <= first <= _length and all these slots are live.
        self.span()[first:].unsafe_deinit_elements()
        self._length = first

    def truncate(mut self, count: Int) raises AlignmentError:
        """Destroy the live suffix in index order. Reject invalid marks."""
        if count < 0 or count > self._length:
            raise AlignmentError.invalid_mark
        self._discard(count)

    def clear(mut self):
        """Destroy live elements in index order, retaining the allocation."""
        self._discard(0)

    def _relocate(mut self, target: Int):
        # The caller validated capacity and size. Transfer only the
        # prefix to fresh, equally aligned storage before releasing it.
        var next = alloc(Layout[Self.T, alignment=Self._align](length=target))
        if self._length:
            # SAFETY: disjoint regions, both of length _length. The old
            # prefix becomes uninitialized and dealloc runs no destructors.
            _ = next.storage()[: self._length].unsafe_init_move_from(
                self.span()
            )
        dealloc(self._storage^)
        self._storage = next^

    def reserve[
        policy: ScratchGrowth = ScratchGrowth.geometric
    ](mut self, required: Int) raises AlignmentError:
        """Grow to at least required slots while preserving all values.

        Keep addresses on a no-op or error. Otherwise move the live
        prefix in O(1 + length) and invalidate prior addresses.
        """
        _ = checked_layout[Self.T, Self.minimum](required)
        if required <= self.capacity():
            return
        var target = required
        comptime if policy == ScratchGrowth.geometric:
            comptime limit = (Int.max - (Self._align.bytes() - 1)) // size_of[
                Self.T
            ]()
            if self.capacity() <= limit // 2:
                target = max(target, 2 * self.capacity())
            else:
                target = limit
        self._relocate(target)

    def shrink_to_fit(mut self):
        """Remove unused capacity, moving retained values if necessary."""
        if self.remaining():
            self._relocate(self._length)

    def reset(mut self, *, retain_limit: Int = Int.max) raises AlignmentError:
        """Clear and free all slots when capacity exceeds the given limit.

        A negative limit raises before destroying any elements.
        """
        if retain_limit < 0:
            raise AlignmentError.negative
        self.clear()
        if self.capacity() > retain_limit:
            self._relocate(0)
