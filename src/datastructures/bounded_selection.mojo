"""Stable streaming selection into bounded storage. See docs/bounded-selection.md."""

from std.bit import count_trailing_zeros, pop_count
from std.collections import ImmSpan, MutSpan
from std.sys import compressed_store

from ._lane_mask import _lane_mask
from .stable_partition import LanePredicate


@fieldwise_init
struct PartitionCounts(Equatable, ImplicitlyCopyable, Writable):
    """Classification counts for the consumed prefix. Constant storage."""

    var matched: Int
    """Items written to the true destination."""

    var rejected: Int
    """Nonmatches, either written to the false destination or skipped."""

    def consumed(self) -> Int:
        """Return the input prefix length in constant time."""
        return self.matched + self.rejected


def partition_copy[
    T: Copyable & Deinitable
](
    source: ImmSpan[T, _],
    matches: MutSpan[T, _],
    rejects: MutSpan[T, _],
    selected: Some[def(T) -> Bool],
) -> PartitionCounts:
    """Copy each item to its selected destination in source order.

    Require three disjoint spans and initialized outputs. Replace only
    written slots. Retain no references. Test once per item until its
    destination is full. This last item is tested but not consumed.
    Resume at counts.consumed(). Empty input gives two zeros.
    O(1 + consumed) work plus predicate, copy and destruction costs.
    Constant auxiliary space.
    """
    var yes = 0
    var no = 0
    for i in range(len(source)):
        if selected(source[i]):
            if yes == len(matches):
                break
            matches[yes] = source[i].copy()
            yes += 1
        else:
            if no == len(rejects):
                break
            rejects[no] = source[i].copy()
            no += 1
    return PartitionCounts(yes, no)


def copy_if[
    T: Copyable & Deinitable
](
    source: ImmSpan[T, _],
    output: MutSpan[T, _],
    selected: Some[def(T) -> Bool],
) -> PartitionCounts:
    """Copy matches in order and count both matches and skipped values.

    Require disjoint spans and initialized output. Preserve the unwritten
    suffix. Test once per item through the first match that does not fit.
    Exclude this item from both counts. Empty gives zeros. Even a full
    buffer skips rejects. No references escape. For c consumed items use
    O(1 + c) work plus predicate and replacement costs, and O(1) scratch.
    """
    var written = 0
    for i in range(len(source)):
        if selected(source[i]):
            if written == len(output):
                return PartitionCounts(written, i - written)
            output[written] = source[i].copy()
            written += 1
    return PartitionCounts(written, len(source) - written)


def copy_if[
    dtype: DType, P: LanePredicate, //, width: Int = 1
](
    source: ImmSpan[Scalar[dtype], _],
    output: MutSpan[Scalar[dtype], _],
    selected: P,
) -> PartitionCounts where (P.dtype == dtype):
    """Copy numeric matches using a pure lane-independent predicate.

    Use the scalar overload's bounds, ownership and prefix rules. Complete
    groups may classify up to width - 1 lanes past the stopping point.
    Width is a power of two in [1, 64]. No padding or extra alignment is
    needed. Use O(width) temporary values and O(1 + consumed + width) work.
    """
    comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid copy width"
    var written = 0
    var i = 0
    comptime if width > 1:
        while len(source) - i >= width:
            # SAFETY: the complete group fits, using scalar alignment.
            var x = source.unsafe_ptr().unsafe_load[width=width](i)
            var keep = selected.matches[width](rebind[SIMD[P.dtype, width]](x))
            var bits = _lane_mask(keep)
            var count = Int(pop_count(bits))
            if count > len(output) - written:
                # The next set bit after these writes is the blocked item.
                while written < len(output):
                    output[written] = source[
                        i + Int(count_trailing_zeros(bits))
                    ]
                    bits &= bits - 1
                    written += 1
                return PartitionCounts(
                    written, i + Int(count_trailing_zeros(bits)) - written
                )
            if count:
                # SAFETY: exactly count selected values fit starting at written.
                compressed_store(
                    x, output.unsafe_ptr().unsafe_offset(written), keep
                )
                written += count
            i += width
    while i < len(source):
        if selected.matches[1](rebind[Scalar[P.dtype]](source[i])):
            if written == len(output):
                break
            output[written] = source[i]
            written += 1
        i += 1
    return PartitionCounts(written, i - written)


def consume_if[
    T: Movable
](
    source: ImmSpan[T, _],
    selected: Some[def(T) -> Bool],
    write: Some[def(T) raises],
) raises -> PartitionCounts:
    """Deliver borrowed matches immediately and return sent and skipped counts.

    Keep the source stable. Test once per item in order, writing each match
    before the next test. Propagate a sink error immediately, retaining
    effects. No calls on empty input, no references retained. O(1) scratch,
    O(1 + visited) work plus callback costs.
    """
    var sent = 0
    for i in range(len(source)):
        if selected(source[i]):
            write(source[i])
            sent += 1
    return PartitionCounts(sent, len(source) - sent)


def consume[
    T: Movable
](source: ImmSpan[T, _], write: Some[def(T) raises]) raises -> Int:
    """Send every item to a sink, borrowing each in source order.

    Keep the source stable. Return the number delivered, zero on empty.
    Stop on the first sink error without undoing effects. No references
    retained. O(1) scratch and O(1 + visited) work plus callback costs.
    """
    return consume_if(source, lambda item: True, write).matched
