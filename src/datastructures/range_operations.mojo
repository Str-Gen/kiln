"""Algorithms over borrowed spans. See docs/range-operations.md."""

from std.collections import MutSpan
from std.sys import simd_width_of


enum RangeError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid position in a borrowed range. No values have moved."""

    case invalid_pivot


def _reverse[T: Movable](values: MutSpan[T, _]):
    """Reverse a possibly empty span without copying its elements."""
    for i in range(len(values) // 2):
        # SAFETY: 0 <= i < len(values) - 1 - i < len(values).
        values.unsafe_swap_elements(i, len(values) - 1 - i)


def rotate[T: Movable](values: MutSpan[T, _], pivot: Int) raises RangeError:
    """Move the first pivot elements behind the rest in their original order.

    Endpoints are no-ops, including zero on empty input. A pivot outside
    [0, len(values)] raises invalid_pivot before any mutation. No references
    escape. Storage stays fixed, but elements can change positions. O(n)
    moves in the worst case, O(1) scratch elements at fixed target width
    and no copies. Long Int spans use the stdlib's vector reversals.
    """
    _rotate[True](values, pivot)


def _rotate[
    T: Movable, //, use_vectors: Bool
](values: MutSpan[T, _], pivot: Int) raises RangeError:
    if pivot < 0 or pivot > len(values):
        raise RangeError.invalid_pivot
    if pivot == 0 or pivot == len(values):
        return
    comptime if use_vectors and T == Int:
        # Amortize three vector loop setups on sufficiently long windows.
        if len(values) >= 16 * simd_width_of[Int]():
            var ints = rebind[MutSpan[Int, values.origin]](values)
            ints[:pivot].reverse()
            ints[pivot:].reverse()
            ints.reverse()
            return
    _reverse(values[:pivot])
    _reverse(values[pivot:])
    _reverse(values)
