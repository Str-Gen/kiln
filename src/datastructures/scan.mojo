"""Ordered prefix scans over borrowed spans or finite iterators."""

from std.bit import log2_floor
from std.collections import ImmSpan
from std.iter import Iterator, StopIteration
from std.memory import bitcast
from .monoid import IntSum, Monoid


def _sum_blocks[
    inclusive: Bool, width: Int
](values: ImmSpan[Int, _], initial: Int) -> List[Int]:
    """Shift and add in UInt so unseeded intermediate groups may wrap."""
    var end = len(values) - len(values) % width
    var carry = SIMD[.uint, width](bitcast[.uint](initial))
    # SAFETY: Complete blocks and the tail initialize exactly n Int slots
    # once. No path raises or reads the output before it is initialized.
    var result = List[Int](unsafe_uninit_length=len(values))
    var dst = result.unsafe_ptr()
    var src = values.unsafe_ptr()
    for i in range(0, end, width):
        # SAFETY: i + width <= end, scalar alignment on both spans.
        var block = bitcast[.uint](src.unsafe_load[width=width](i))
        comptime for stage in range(log2_floor(width)):
            block += block.shift_right[1 << stage]()
        var prefixes = block
        comptime if not inclusive:
            prefixes = block.shift_right[1]()
        prefixes += carry
        carry += SIMD[.uint, width](block[width - 1])
        # SAFETY: Store one full block in the corresponding fresh slots.
        dst.unsafe_store[width=width](i, bitcast[.int](prefixes))
    var acc = carry[0]
    for i in range(end, len(values)):
        var following = acc + bitcast[.uint](values[i])
        # SAFETY: i indexes an uninitialized slot after the complete blocks.
        dst.unsafe_store(i, bitcast[.int](following if inclusive else acc))
        acc = following
    return result^


def _scan[
    M: Monoid, inclusive: Bool, width: Int
](values: ImmSpan[M.Value, _], var acc: M.Value) -> List[M.Value]:
    comptime assert width > 0 and (width & (width - 1)) == 0
    comptime if M == IntSum and width > 1:
        var ints = rebind[ImmSpan[Int, values.origin]](values)
        return rebind_var[List[M.Value]](
            _sum_blocks[inclusive, width](ints, rebind[Int](acc))
        )
    var result = List[M.Value](capacity=len(values))
    for value in values:
        comptime if inclusive:
            acc = M.combine(acc, value)
            result.append(acc.copy())
        else:
            var following = M.combine(acc, value)
            result.append(acc^)
            acc = following^
    return result^


def inclusive_scan[
    M: Monoid, width: Int = 1
](values: ImmSpan[M.Value, _], initial: M.Value = M.identity()) -> List[
    M.Value
]:
    """Own the left folds of initial and values through each index.

    Positive power-of-two width selects IntSum blocks. Other policies
    always fold in order. Bounds assume fixed width.
    Empty input gives an empty list. No input mutation or escaping borrows.
    Require valid monoid operations and representable intermediate results.
    O(n+1) time and output, O(1) scratch for constant-cost values.
    """
    return _scan[M, True, width](values, initial.copy())


def exclusive_scan[
    M: Monoid, width: Int = 1
](values: ImmSpan[M.Value, _], initial: M.Value = M.identity()) -> List[
    M.Value
]:
    """Own the left folds of initial and values strictly before each index.

    Positive power-of-two width selects IntSum blocks. Other policies
    always fold in order. Bounds assume fixed width.
    Empty input gives an empty list. No input mutation or escaping borrows.
    Require valid monoid operations and representable results through the final
    combine. O(n+1) time and output, O(1) scratch for constant-cost values.
    """
    return _scan[M, False, width](values, initial.copy())


def _consume_scan[
    M: Monoid, inclusive: Bool, I: Iterator
](mut source: I, var acc: M.Value) -> List[M.Value] where I.Element == M.Value:
    var result = List[M.Value]()
    while True:
        try:
            var x = rebind_var[M.Value](next(source))
            var following = M.combine(acc, x)
            comptime if inclusive:
                result.append(following.copy())
            else:
                result.append(acc^)
            acc = following^
        except StopIteration:
            break
    return result^


def inclusive_scan[
    I: Iterator, //, M: Monoid
](mut source: I, initial: M.Value = M.identity()) -> List[M.Value] where (
    I.Element == M.Value
):
    """Consume a finite iterator in order, returning prefixes through each item.

    Pull through the first StopIteration. No retained borrow or input
    buffer. Empty gives an empty list. Require a representable output
    and intermediate values. O(1+n) total work and output with O(1)
    extra storage for constant-time pulls and value operations.
    """
    return _consume_scan[M, True](source, initial.copy())


def exclusive_scan[
    I: Iterator, //, M: Monoid
](mut source: I, initial: M.Value = M.identity()) -> List[M.Value] where (
    I.Element == M.Value
):
    """Consume a finite iterator, returning prefixes before each item.

    Same costs, requirements and exhaustion as the inclusive overload.
    Compute the final combine even though it has no output position.
    """
    return _consume_scan[M, False](source, initial.copy())
