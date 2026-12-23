"""Algorithms over borrowed spans. See docs/range-operations.md."""

from std.collections import ImmSpan, MutSpan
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


def _byte_mismatch[
    width: Int, backwards: Bool
](left: ImmSpan[UInt8, _], right: ImmSpan[UInt8, _]) -> Optional[Int]:
    """Skip equal byte blocks before locating the first differing lane."""
    comptime assert width > 0 and (width & (width - 1)) == 0
    comptime if backwards:
        if len(left) != len(right):
            return max(len(left), len(right)) - 1

    var limit = min(len(left), len(right))
    var seen = 0
    comptime if width > 1:
        while limit - seen >= width:
            var i = limit - seen - width if backwards else seen
            # SAFETY: [i, i+width) is inside both spans. Unaligned
            # byte loads require only the element alignment.
            var a = left.unsafe_ptr().unsafe_load[width=width](i)
            var b = right.unsafe_ptr().unsafe_load[width=width](i)
            if a != b:
                break
            seen += width
    while seen < limit:
        var i = limit - 1 - seen if backwards else seen
        if left[i] != right[i]:
            return i
        seen += 1
    if len(left) != len(right):
        return limit
    return None


def first_mismatch[
    T: Equatable, //, width: Int = 1
](left: ImmSpan[T, _], right: ImmSpan[T, _]) -> Optional[Int]:
    """First unequal or missing position, or None for equal spans.

    Compare positions from zero. A proper prefix differs at its length.
    Both empty gives None. Borrow both inputs without mutation or escaping
    references. O(min(m, n) + 1) time, O(1) space and no element copies.
    For UInt8 only, a power-of-two width > 1 skips equal byte blocks.
    Costs assume fixed width. The default compares scalar elements.
    """
    comptime assert width == 1 or T == UInt8
    comptime if T == UInt8:
        return _byte_mismatch[width, False](
            rebind[ImmSpan[UInt8, left.origin]](left),
            rebind[ImmSpan[UInt8, right.origin]](right),
        )
    else:
        return first_mismatch(left, right, lambda a, b: a == b)


def first_mismatch[
    L: AnyType, R: AnyType
](
    left: ImmSpan[L, _], right: ImmSpan[R, _], equal: Some[def(L, R) -> Bool]
) -> Optional[Int]:
    """As first_mismatch. Stop at the first false equal(left[i], right[i])."""
    var limit = min(len(left), len(right))
    for i in range(limit):
        if not equal(left[i], right[i]):
            return i
    if len(left) != len(right):
        return limit
    return None


def last_mismatch[
    T: Equatable, //, width: Int = 1
](left: ImmSpan[T, _], right: ImmSpan[T, _]) -> Optional[Int]:
    """Last unequal or missing position, or None for equal spans.

    Unequal lengths give the last index of the longer span in O(1).
    Both empty gives None. Borrow both inputs without mutation or escaping
    references. O(min(m, n) + 1) time, O(1) space and no element copies.
    For UInt8 only, a power-of-two width > 1 skips equal byte blocks.
    Costs assume fixed width. The default compares scalar elements.
    """
    comptime assert width == 1 or T == UInt8
    comptime if T == UInt8:
        return _byte_mismatch[width, True](
            rebind[ImmSpan[UInt8, left.origin]](left),
            rebind[ImmSpan[UInt8, right.origin]](right),
        )
    else:
        return last_mismatch(left, right, lambda a, b: a == b)


def last_mismatch[
    L: AnyType, R: AnyType
](
    left: ImmSpan[L, _], right: ImmSpan[R, _], equal: Some[def(L, R) -> Bool]
) -> Optional[Int]:
    """As last_mismatch. Test from the right only if lengths agree."""
    if len(left) != len(right):
        return max(len(left), len(right)) - 1
    for i in range(len(left) - 1, -1, -1):
        if not equal(left[i], right[i]):
            return i
    return None


def minmax_indices[
    T: Comparable
](values: ImmSpan[T, _]) -> Optional[Tuple[Int, Int]]:
    """Indices of the first minimum and last maximum under <, or None if empty.

    Require a strict weak ordering. Borrow values without changing them
    or retaining references. One pass, exactly floor(3(n-1)/2) comparisons
    for positive n, O(1) scratch, no allocation and no element copies.
    """
    return minmax_indices(values, _ascending[T])


def minmax_indices[
    T: AnyType
](values: ImmSpan[T, _], less: Some[def(T, T) -> Bool]) -> Optional[
    Tuple[Int, Int]
]:
    """As minmax_indices, using the supplied strict weak order."""
    var n = len(values)
    if n == 0:
        return None

    var low = 0
    var high = 0
    var i = 1
    if n % 2 == 0:
        if less(values[1], values[0]):
            low = 1
        else:
            high = 1
        i = 2

    # The prefix has both tie rules established and the rest has even length.
    while i < n:
        # Equal pairs keep the earlier minimum and later maximum.
        var flipped = less(values[i + 1], values[i])
        var smaller = i + Int(flipped)
        var larger = i + Int(not flipped)
        low = smaller if less(values[smaller], values[low]) else low
        high = high if less(values[larger], values[high]) else larger
        i += 2
    return (low, high)
