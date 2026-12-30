"""Whole-element alignment, checked layouts and reusable typed storage."""
from std.collections import Span
from std.sys import align_of, size_of


@inline(.always)
def typed_alignment[T: AnyType, minimum: Int = 1]() -> Int:
    """Return max(natural alignment, minimum) for a power-of-two minimum."""
    comptime assert (
        minimum > 0 and minimum.is_power_of_two()
    ), "minimum must be a positive power of two"
    return max(align_of[T](), minimum)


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
