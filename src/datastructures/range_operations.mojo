"""Algorithms over borrowed spans. See docs/range-operations.md."""

from std.collections import MutSpan
from std.sys import simd_width_of
from .bounds import _ascending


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


def next_permutation[T: Movable & Comparable](values: MutSpan[T, _]) -> Bool:
    """Advance one lexicographic step under < and return True.

    At the last arrangement restore the first and return False. Empty
    and singleton spans return False unchanged. Elements can move, even
    among equivalent keys. No copies, allocation or escaping borrows.
    Worst case O(n) comparisons and moves, O(1) temporary elements.
    """
    return next_permutation(values, _ascending[T])


def next_permutation[
    T: Movable
](values: MutSpan[T, _], less: Some[def(T, T) -> Bool]) -> Bool:
    """As next_permutation, using the supplied strict weak order."""
    if len(values) < 2:
        return False

    # Find the longest nonincreasing suffix.
    var first = len(values) - 1
    while first > 0 and not less(values[first - 1], values[first]):
        first -= 1
    if first == 0:
        _reverse(values)
        return False

    # The rightmost strict successor leaves the suffix nonincreasing.
    var pivot = first - 1
    var successor = len(values) - 1
    while successor > first and not less(values[pivot], values[successor]):
        successor -= 1
    # SAFETY: 0 <= pivot < first <= successor < len(values).
    values.unsafe_swap_elements(pivot, successor)
    _reverse(values[first:])
    return True


def prev_permutation[T: Movable & Comparable](values: MutSpan[T, _]) -> Bool:
    """Step back one arrangement under < and return True.

    At the first arrangement restore the last and return False. Empty
    and singleton spans return False unchanged. Elements can move, even
    among equivalent keys. No copies, allocation or escaping borrows.
    Worst case O(n) comparisons and moves, O(1) temporary elements.
    """
    return prev_permutation(values, _ascending[T])


def prev_permutation[
    T: Movable
](values: MutSpan[T, _], less: Some[def(T, T) -> Bool]) -> Bool:
    """As prev_permutation, using the supplied strict weak order."""
    return next_permutation(values, lambda a, b {less}: less(b, a))
