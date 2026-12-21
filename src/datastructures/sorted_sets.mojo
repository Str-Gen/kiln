"""Duplicate-preserving set operations. See docs/sorted-sets.md."""

from std.collections import ImmSpan
from .bounds import _ascending, _gallop_index


comptime _union = 0
comptime _intersection = 1
comptime _difference = 2
comptime _symmetric = 3


def _merge[
    T: Copyable & Deinitable, //, op: Int, gallop: Bool = False
](
    left: ImmSpan[T, _],
    right: ImmSpan[T, _],
    less: Some[def(T, T) -> Bool],
) -> List[T]:
    comptime assert not gallop or op == _intersection
    # Each reservation is a lower bound on result length.
    var result = List[T]()
    comptime if op == _union:
        result.reserve(max(len(left), len(right)))
    elif op == _difference:
        result.reserve(max(0, len(left) - len(right)))
    elif op == _symmetric:
        result.reserve(abs(len(left) - len(right)))

    comptime keep_left = op != _intersection
    comptime keep_right = op == _union or op == _symmetric
    comptime keep_pair = op == _union or op == _intersection
    var i = 0
    var j = 0
    # Heads are the first unprocessed records. Only a strictly earlier
    # head can be discarded unpaired while both spans are nonempty.
    while i < len(left) and j < len(right):
        if less(left[i], right[j]):
            comptime if keep_left:
                result.append(left[i].copy())
            comptime if gallop:
                i = _gallop_index(left, right[j], less, i)
            else:
                i += 1
        elif less(right[j], left[i]):
            comptime if keep_right:
                result.append(right[j].copy())
            comptime if gallop:
                j = _gallop_index(right, left[i], less, j)
            else:
                j += 1
        else:
            comptime if keep_pair:
                result.append(left[i].copy())
            i += 1
            j += 1
    comptime if keep_left:
        result.extend(left[i:])
    comptime if keep_right:
        result.extend(right[j:])
    return result^


def set_union[
    T: Copyable & Deinitable & Comparable
](left: ImmSpan[T, _], right: ImmSpan[T, _]) -> List[T]:
    """Copy all left records and unmatched right records in ascending order.

    Borrow sorted spans without mutation. Empty sides contribute no records.
    O(n+m+1) worst-case work and O(1) scratch beyond the owned result.
    """
    return _merge[_union](left, right, _ascending[T])


def set_union[
    T: Copyable & Deinitable
](
    left: ImmSpan[T, _], right: ImmSpan[T, _], less: Some[def(T, T) -> Bool]
) -> List[T]:
    """As set_union, with inputs sorted by the strict weak order less."""
    return _merge[_union](left, right, less)


def set_intersection[
    T: Copyable & Deinitable & Comparable, //, *, gallop: Bool = False
](left: ImmSpan[T, _], right: ImmSpan[T, _]) -> List[T]:
    """Copy the paired prefixes of left runs in ascending order.

    Optional galloping skips long unmatched runs by exponential search.
    Borrow sorted spans without mutation. An empty side gives an empty list.
    O(n+m+1) worst-case work and O(1) scratch beyond the owned result.
    """
    return _merge[_intersection, gallop](left, right, _ascending[T])


def set_intersection[
    T: Copyable & Deinitable, //, *, gallop: Bool = False
](
    left: ImmSpan[T, _], right: ImmSpan[T, _], less: Some[def(T, T) -> Bool]
) -> List[T]:
    """As set_intersection, with inputs sorted by the strict weak order less."""
    return _merge[_intersection, gallop](left, right, less)


def set_difference[
    T: Copyable & Deinitable & Comparable
](left: ImmSpan[T, _], right: ImmSpan[T, _]) -> List[T]:
    """Copy unpaired suffixes of left runs in ascending order.

    Borrow sorted spans without mutation. Empty right gives a copy of left.
    Empty left gives an empty list. O(n+m+1) worst-case work and O(1)
    scratch beyond the owned result.
    """
    return _merge[_difference](left, right, _ascending[T])


def set_difference[
    T: Copyable & Deinitable
](
    left: ImmSpan[T, _], right: ImmSpan[T, _], less: Some[def(T, T) -> Bool]
) -> List[T]:
    """As set_difference, with inputs sorted by the strict weak order less."""
    return _merge[_difference](left, right, less)


def set_symmetric_difference[
    T: Copyable & Deinitable & Comparable
](left: ImmSpan[T, _], right: ImmSpan[T, _]) -> List[T]:
    """Copy the unpaired suffixes of both inputs' runs in ascending order.

    Borrow sorted spans without mutation. Empty sides contribute no records.
    O(n+m+1) worst-case work and O(1) scratch beyond the owned result.
    """
    return _merge[_symmetric](left, right, _ascending[T])


def set_symmetric_difference[
    T: Copyable & Deinitable
](
    left: ImmSpan[T, _], right: ImmSpan[T, _], less: Some[def(T, T) -> Bool]
) -> List[T]:
    """As set_symmetric_difference under the given strict weak order."""
    return _merge[_symmetric](left, right, less)
