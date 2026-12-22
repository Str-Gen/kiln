"""Algorithms for ordered spans. See docs/sorted-operations.md."""

from std.collections import ImmSpan, MutSpan
from .bounds import _ascending, lower_bound, upper_bound
from .range_operations import minmax_indices
from .selection import SelectionError, nth_element, smallest_k


def _expand_repair[
    T: AnyType
](
    values: ImmSpan[T, _],
    first: Int,
    last: Int,
    less: Some[def(T, T) -> Bool],
) -> Tuple[Int, Int]:
    # The first and last adjacent inversions force the inclusive interval
    # [first, last]. Both exterior ranges are individually sorted.
    var (low, high) = minmax_indices(values[first : last + 1], less).value()
    var begin = upper_bound(values[:first], values[first + low], less)
    var end = last + 1
    end += lower_bound(values[end:], values[first + high], less)
    return (begin, end)


def unsorted_interval[
    T: Comparable, //, *, width: Int = 1
](values: ImmSpan[T, _]) -> Tuple[Int, Int]:
    """Shortest half-open window whose stable sort orders the whole span.

    Return (0, 0) for already sorted input, including empty. Require a
    strict weak order under <. Borrow without mutation or escaping references.
    Worst-case O(n+1) comparisons, no copies or allocation, O(1) scratch.
    A power-of-two width > 1 checks adjacent Int pairs in blocks. Costs
    assume fixed width. The default scans scalar values.
    """
    comptime assert width == 1 or T == Int
    return _repair[width](values, _ascending[T])


def unsorted_interval[
    T: AnyType
](values: ImmSpan[T, _], less: Some[def(T, T) -> Bool]) -> Tuple[Int, Int]:
    """As unsorted_interval, using a supplied strict weak order."""
    return _repair[1](values, less)


def _ordered_block[width: Int](values: ImmSpan[Int, _], start: Int) -> Bool:
    # SAFETY: callers ensure 0 <= start and start + width < len(values).
    # Two overlapping loads check all adjacent pairs, even across a block
    # boundary. Only Int alignment is required.
    var a = values.unsafe_ptr().unsafe_load[width=width](start)
    var b = values.unsafe_ptr().unsafe_load[width=width](start + 1)
    return not any(b.lt(a))


def _repair[
    T: AnyType, //, width: Int
](values: ImmSpan[T, _], less: Some[def(T, T) -> Bool]) -> Tuple[Int, Int]:
    comptime assert width > 0 and (width & (width - 1)) == 0
    var n = len(values)
    var first = 0
    comptime if width > 1:
        var ints = rebind[ImmSpan[Int, values.origin]](values)
        while n - 1 - first >= width and _ordered_block[width](ints, first):
            first += width
    while first + 1 < n and not less(values[first + 1], values[first]):
        first += 1
    if first + 1 >= n:
        return (0, 0)
    var last = n - 1
    comptime if width > 1:
        var ints = rebind[ImmSpan[Int, values.origin]](values)
        while last - first >= width and _ordered_block[width](
            ints, last - width
        ):
            last -= width
    while last > first + 1 and not less(values[last], values[last - 1]):
        last -= 1
    return _expand_repair(values, first, last, less)


def sort_subrange[
    T: Movable & Comparable
](values: MutSpan[T, _], start: Int, end: Int) raises SelectionError:
    """Place global ranks [start, end) in ascending order under <.

    Require a strict weak ordering. An invalid interval outside
    0 <= start <= end <= n raises invalid_interval before mutation.
    Empty intervals do nothing. Otherwise the entire span may move,
    with no stability guarantee, no copies or allocation, and no
    escaping borrows. For k requested ranks, worst-case O(n + k log(k+1))
    comparisons and moves, O(log(n+1)) stack. Storage stays fixed.
    """
    sort_subrange(values, start, end, _ascending[T])


def sort_subrange[
    T: Movable
](
    values: MutSpan[T, _], start: Int, end: Int, less: Some[def(T, T) -> Bool]
) raises SelectionError:
    """As sort_subrange, using a supplied strict weak order."""
    if start < 0 or start > end or end > len(values):
        raise SelectionError.invalid_interval
    if start == end:
        return
    if start == 0:
        _ = smallest_k[sorted=True](values, end, less)
        return
    # Rank start now separates the excluded prefix from all later ranks.
    nth_element(values, start, less)
    if start + 1 < end:
        _ = smallest_k[sorted=True](values[start + 1 :], end - start - 1, less)
