"""Ordered streaming algorithms on borrowed spans."""

from std.collections import ImmSpan
from std.bit import log2_floor
from std.memory import bitcast
from .monoid import IntSum, Monoid


union StreamError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid streaming inputs, detected before the first output."""

    case length_mismatch()


def _segmented_sum[
    width: Int
](values: ImmSpan[Int, _], flags: ImmSpan[UInt8, _], initial: Int) -> List[Int]:
    """Full equal-length blocks then tail. Unseeded subgroups may wrap."""
    var end = len(values) - len(values) % width
    var seed = SIMD[.uint, width](bitcast[.uint](initial))
    var carry = seed
    var zero = SIMD[.uint, width](0)
    # SAFETY: Each output index receives one initialized Int below before
    # the list can be read. All input lengths were checked by the caller.
    var result = List[Int](unsafe_uninit_length=len(values))
    var dst = result.unsafe_ptr()
    var src = values.unsafe_ptr()
    var masks = flags.unsafe_ptr()
    for i in range(0, end, width):
        # SAFETY: Both spans have at least width lanes at i. Require
        # only scalar alignment, including on a misaligned subspan.
        var block = bitcast[.uint](src.unsafe_load[width=width](i))
        var starts = masks.unsafe_load[width=width](i)
        if starts.reduce_or() == 0:
            comptime for stage in range(log2_floor(width)):
                block += block.shift_right[1 << stage]()
            block += carry
        elif starts.ne(0).reduce_and():
            block += seed
        else:
            comptime for stage in range(log2_floor(width)):
                var preceding = block.shift_right[1 << stage]()
                block += starts.eq(0).select(preceding, zero)
                starts |= starts.shift_right[1 << stage]()
            block += starts.eq(0).select(carry, seed)
        carry = SIMD[.uint, width](block[width - 1])
        # SAFETY: Full distinct output block in bounds as above.
        dst.unsafe_store[width=width](i, bitcast[.int](block))
    var acc = carry[0]
    for i in range(end, len(values)):
        if flags[i] != 0:
            acc = seed[0]
        acc += bitcast[.uint](values[i])
        # SAFETY: i indexes a distinct remaining output slot.
        dst.unsafe_store(i, bitcast[.int](acc))
    return result^


def segmented_inclusive_scan[
    M: Monoid, width: Int = 1
](
    values: ImmSpan[M.Value, _],
    flags: ImmSpan[UInt8, _],
    initial: M.Value = M.identity(),
) raises StreamError -> List[M.Value]:
    """Own seeded left folds. Restart before each nonzero flag and at zero.

    Require equal lengths (else length_mismatch), associative combine
    and representable seeded prefixes. Empty spans produce an empty list.
    No mutation or escaping borrows. O(n+1) time and output, O(1)
    scratch for constant-cost elements and operations and fixed width.
    Any positive power of two width is valid. Only IntSum uses SIMD.
    """
    if len(values) != len(flags):
        raise StreamError.length_mismatch()
    comptime assert width > 0 and (width & (width - 1)) == 0
    comptime if M == IntSum and width > 1:
        var ints = rebind[ImmSpan[Int, values.origin]](values)
        return rebind_var[List[M.Value]](
            _segmented_sum[width](ints, flags, rebind[Int](initial))
        )
    var result = List[M.Value](capacity=len(values))
    var acc = initial.copy()
    for i in range(len(values)):
        if flags[i] != 0:
            acc = initial.copy()
        acc = M.combine(acc, values[i])
        result.append(acc.copy())
    return result^
