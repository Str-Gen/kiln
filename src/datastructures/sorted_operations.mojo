"""Algorithms for ordered spans. See docs/sorted-operations.md."""

from std.collections import ImmSpan, MutSpan
from .bounds import _ascending, lower_bound, upper_bound
from .range_operations import RangeError, minmax_indices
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


def _group_side[
    T: Movable
](
    values: MutSpan[T, _],
    selected: Some[def(T) -> Bool],
    matches_first: Bool,
    mut destinations: List[Int],
) -> Int:
    """Stably partition one side and return its first group length."""
    destinations.clear()
    var leading = 0
    var trailing = 0
    for i in range(len(values)):
        if selected(values[i]) == matches_first:
            destinations.append(leading)
            leading += 1
        else:
            # Encode the rank in the second group until its base is known.
            destinations.append(~trailing)
            trailing += 1

    if leading and trailing:
        for i in range(len(values)):
            if destinations[i] < 0:
                destinations[i] = leading + ~destinations[i]
        for i in range(len(values)):
            while destinations[i] != i:
                var j = destinations[i]
                # SAFETY: the destinations are a permutation of [0,n).
                # The record now at j is final. Its mark follows it.
                values.unsafe_swap_elements(i, j)
                destinations[i] = destinations[j]
                destinations[j] = j
    return leading


def gather[
    T: Movable
](
    values: MutSpan[T, _], pivot: Int, selected: Some[def(T) -> Bool]
) raises RangeError -> Tuple[Int, Int]:
    """Group selected records around a gap and return their half-open bounds.

    The gap can be anywhere in [0,n]. Reject an invalid pivot before
    inspection or mutation. Match each record once from left to right.
    Stay on each side of the gap and preserve relative order within
    each class. No matches give (pivot, pivot), including (0, 0) on
    empty input. Positions can change. No escaping references or copies.
    Worst-case O(n+1) time with max(pivot, n-pivot) scratch indices.
    """
    if pivot < 0 or pivot > len(values):
        raise RangeError.invalid_pivot
    var scratch = List[Int](capacity=max(pivot, len(values) - pivot))
    var lo = _group_side(values[:pivot], selected, False, scratch)
    var count = _group_side(values[pivot:], selected, True, scratch)
    return (lo, pivot + count)


def _merge_runs[
    T: Movable & Deinitable, //, backwards: Bool
](values: MutSpan[T, _], pivot: Int, less: Some[def(T, T) -> Bool]) -> Int:
    """Buffer the shorter run, then fill its slots from the outside in."""
    var n = len(values)
    var count = n - pivot if backwards else pivot
    var buffer = List[T](capacity=count)
    var ptr = values.unsafe_ptr()
    # SAFETY: take distinct live elements of the smaller run. The next
    # element needed from this run will be at the back of the buffer.
    # No operation can raise after the first move.
    for i in range(count):
        var source = pivot + i if backwards else pivot - 1 - i
        buffer.append(ptr.unsafe_offset(source).unsafe_take_pointee())

    comptime step = -1 if backwards else 1
    var other = pivot - 1 if backwards else pivot
    var dest = n - 1 if backwards else 0
    while buffer:
        # SAFETY: there are len(buffer) uninitialized slots from dest
        # up to but excluding other. The unbuffered run beyond is live.
        # Take from the left on ties going forward, right going backward.
        var use_other: Bool
        comptime if backwards:
            use_other = other >= 0 and less(
                buffer[len(buffer) - 1], ptr[unsafe_offset=other]
            )
        else:
            use_other = other < n and less(
                ptr[unsafe_offset=other], buffer[len(buffer) - 1]
            )
        if use_other:
            var moving = ptr.unsafe_offset(other).unsafe_take_pointee()
            ptr.unsafe_offset(dest).unsafe_write(moving^)
            other += step
        else:
            ptr.unsafe_offset(dest).unsafe_write(buffer.pop())
        dest += step
    # All slots are live again and any remaining run is already in place.
    return buffer.capacity()


def _merge_capacity[
    T: Movable & Deinitable
](
    values: MutSpan[T, _], pivot: Int, less: Some[def(T, T) -> Bool]
) raises RangeError -> Int:
    """Return actual temporary element capacity for the space bound tests."""
    if pivot < 0 or pivot > len(values):
        raise RangeError.invalid_pivot
    if (
        pivot == 0
        or pivot == len(values)
        or not less(values[pivot], values[pivot - 1])
    ):
        return 0
    if pivot <= len(values) - pivot:
        return _merge_runs[False](values, pivot, less)
    return _merge_runs[True](values, pivot, less)


def inplace_merge[
    T: Movable & Deinitable & Comparable
](values: MutSpan[T, _], pivot: Int) raises RangeError:
    """Stably merge sorted runs [0, pivot) and [pivot, n) in place.

    Require each run ordered by <. Reject invalid pivots before inspection
    or mutation. An empty run or ordered join is an O(1) no-op. Positions
    can change within the same storage. No copies or escaping borrows.
    Worst-case O(n) comparisons and moves, min(pivot, n-pivot) buffered
    elements plus O(1) scratch. The left run wins equivalent keys.
    """
    inplace_merge(values, pivot, _ascending[T])


def inplace_merge[
    T: Movable & Deinitable
](
    values: MutSpan[T, _], pivot: Int, less: Some[def(T, T) -> Bool]
) raises RangeError:
    """As inplace_merge, with both runs sorted by strict weak order less."""
    _ = _merge_capacity(values, pivot, less)
