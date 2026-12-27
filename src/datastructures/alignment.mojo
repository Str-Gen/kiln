"""Checked byte offsets, aligned subspans, initialized storage and an arena."""

from std.collections import Span
from std.memory import Alignment, Allocation, alloc, dealloc, Layout
from std.sys import align_of, size_of


enum AlignmentError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid byte request, unrepresentable size or exhausted buffer."""

    case invalid_alignment
    case negative
    case overflow
    case no_space
    case invalid_mark


@inline(.always)
def _mask(alignment: Int) raises AlignmentError -> Int:
    if alignment <= 0 or (alignment & (alignment - 1)) != 0:
        raise AlignmentError.invalid_alignment
    return alignment - 1


def alignment_padding(offset: Int, alignment: Int) raises AlignmentError -> Int:
    """Bytes until the next boundary, including zero on a boundary. O(1).

    Require a nonnegative offset and a positive power of two. The padding
    itself fits even if the resulting position would overflow.
    """
    var mask = _mask(alignment)
    if offset < 0:
        raise AlignmentError.negative
    return (-offset) & mask


def checked_align_up(offset: Int, alignment: Int) raises AlignmentError -> Int:
    """Round a nonnegative offset up to a power of two in O(1)."""
    var pad = alignment_padding(offset, alignment)
    if pad > Int.max - offset:
        raise AlignmentError.overflow
    return offset + pad


def checked_align_down(
    offset: Int, alignment: Int
) raises AlignmentError -> Int:
    """Round a nonnegative offset down to a power of two in O(1)."""
    var mask = _mask(alignment)
    if offset < 0:
        raise AlignmentError.negative
    return offset & ~mask


def alignment_padding[
    w: SIMDLength
](offsets: SIMD[DType.int64, w], alignment: Int) raises AlignmentError -> SIMD[
    DType.int64, w
]:
    """Pad each nonnegative offset independently with one shared alignment."""
    var mask = Int64(_mask(alignment))
    if offsets.lt(0).reduce_or():
        raise AlignmentError.negative
    return (-offsets) & mask


def checked_align_up[
    w: SIMDLength
](offsets: SIMD[DType.int64, w], alignment: Int) raises AlignmentError -> SIMD[
    DType.int64, w
]:
    """Round up each offset. Reject the entire vector on any bad lane."""
    var mask = Int64(_mask(alignment))
    if offsets.lt(0).reduce_or():
        raise AlignmentError.negative
    # Int.max ends in ones. Int.max-mask is the last aligned value.
    if offsets.gt(Int64(Int.max) - mask).reduce_or():
        raise AlignmentError.overflow
    return (offsets + mask) & ~mask


def checked_align_down[
    w: SIMDLength
](offsets: SIMD[DType.int64, w], alignment: Int) raises AlignmentError -> SIMD[
    DType.int64, w
]:
    """Round down each offset. Reject the entire vector on any bad lane."""
    var mask = Int64(_mask(alignment))
    if offsets.lt(0).reduce_or():
        raise AlignmentError.negative
    return offsets & ~mask


@inline(.always)
def _fit(
    address: Int, available: Int, count: Int, alignment: Int
) raises AlignmentError -> Int:
    var mask = _mask(alignment)
    if count < 0:
        raise AlignmentError.negative
    # Mask before negation. A pointer need not fit a positive Int.
    var pad = (-(address & mask)) & mask
    if pad > available or count > available - pad:
        raise AlignmentError.no_space
    return pad


def aligned_subspan[
    mut: Bool, //, o: Origin[mut=mut]
](
    data: Span[UInt8, o], count: Int, alignment: Int
) raises AlignmentError -> Span[UInt8, o]:
    """Borrow count bytes at the first aligned address in data. O(1).

    Keep the input origin and mutability. Require a positive power of
    two and room for both padding and bytes, even for zero length.
    """
    var start = _fit(Int(data.unsafe_ptr()), len(data), count, alignment)
    return data[start : start + count]


struct AlignedBuffer[T: Movable & Deinitable, alignment: Int](Movable, Sized):
    """Own a fixed, initialized array with the given base alignment.

    Moving the buffer transfers the allocation intact. End borrows
    before moving or dropping it. Destruction takes O(n) plus the
    element destructor costs.
    """

    comptime _align = Alignment.of_bytes[Self.alignment]()
    var _storage: Allocation[Self.T, alignment=Self._align]

    @staticmethod
    def _layout(
        count: Int,
    ) raises AlignmentError -> Layout[Self.T, alignment=Self._align]:
        comptime assert size_of[Self.T]() > 0, "elements must occupy storage"
        comptime assert (
            Self.alignment >= align_of[Self.T]()
        ), "alignment smaller than element alignment"
        if count < 0:
            raise AlignmentError.negative
        if count > (Int.max - (Self.alignment - 1)) // size_of[Self.T]():
            raise AlignmentError.overflow
        return Layout[Self.T, alignment=Self._align](length=count)

    def __init__(
        out self, count: Int, *, init_with: Some[def(Int) -> Self.T]
    ) raises AlignmentError:
        """Initialize from a non-raising function in index order.

        O(n) time and storage plus callback costs. Reject a negative count
        or excessive byte size before allocation.
        """
        self._storage = alloc(Self._layout(count))
        # SAFETY: all slots are fresh, and the callback cannot raise.
        _ = self._storage.storage().unsafe_init_with(init_with)

    def __init__(
        out self, count: Int, *, try_init_with: Some[def(Int) raises -> Self.T]
    ) raises:
        """Initialize in index order. O(n) time and storage plus callback costs.

        Reject a negative count or an overflowing byte size before the
        first call. Discard completed elements on callback failure.
        """
        var storage = alloc(Self._layout(count))
        var live = 0
        try:
            var slots = storage.storage()
            while live < count:
                # SAFETY: this slot is allocated and has never been written.
                slots[live].unsafe_write(try_init_with(live))
                live += 1
        except e:
            # SAFETY: exactly the first live slots were initialized.
            storage.unsafe_span()[:live].unsafe_deinit_elements()
            dealloc(storage^)
            raise e^
        self._storage = storage^

    def __deinit__(deinit self):
        # SAFETY: success initializes the entire allocation. The API
        # only lends views and never removes an individual element.
        self._storage.unsafe_span().unsafe_deinit_elements()
        dealloc(self._storage^)

    def __len__(self) -> Int:
        """Return the number of initialized elements in O(1)."""
        return len(self._storage)

    @inline(.always)
    def span(
        ref self,
    ) -> Span[Self.T, origin_of(self._storage.unsafe_span()[0])]:
        """Borrow all elements in O(1), writable on a mutable buffer."""
        # SAFETY: every element is initialized for this buffer's lifetime.
        return self._storage.unsafe_span()


struct AlignedArena[base_alignment: Int = 64](Movable, Sized):
    """Bounded, zero-filled byte storage with a rewindable cursor.

    Reserve offsets from the aligned base. The requested record
    alignment may exceed the base alignment. Finish all uses of
    reclaimed bytes before rewinding.
    """

    var _buffer: AlignedBuffer[UInt8, Self.base_alignment]
    var _used: Int

    def __init__(out self, capacity: Int) raises AlignmentError:
        """Own capacity zero bytes. O(capacity+1) time and space."""

        def zero(i: Int) -> UInt8:
            return 0

        self._buffer = AlignedBuffer[UInt8, Self.base_alignment](
            capacity, init_with=zero
        )
        self._used = 0

    def __len__(self) -> Int:
        """Return the used count in bytes, including padding. O(1)."""
        return self._used

    def remaining(self) -> Int:
        """Return the number of available bytes before padding. O(1)."""
        return len(self._buffer) - self._used

    @inline(.always)
    def span(ref self) -> Span[UInt8, origin_of(self._buffer.span()[0])]:
        """Borrow the entire used prefix including padding in O(1)."""
        return self._buffer.span()[: self._used]

    @inline(.always)
    def reserve(
        mut self, count: Int, alignment: Int
    ) raises AlignmentError -> Int:
        """Advance over padding and count zero bytes, returning the offset.

        O(1). Zero length still consumes padding. Failure leaves all bytes
        and the cursor unchanged.
        """
        var rest = self._buffer.span()[self._used :]
        var pad = _fit(Int(rest.unsafe_ptr()), len(rest), count, alignment)
        var start = self._used + pad
        self._used = start + count
        return start

    def rewind(mut self, mark: Int) raises AlignmentError:
        """Clear and invalidate the suffix from mark in O(len(self)-mark+1).

        Accept any byte position in [0,len(self)] including the ends.
        """
        if mark < 0 or mark > self._used:
            raise AlignmentError.invalid_mark
        self._buffer.span()[mark : self._used].fill(0)
        self._used = mark
