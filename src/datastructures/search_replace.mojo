"""Linear prefix search and original-offset transformations. See docs/search-replace.md."""

from std.collections import ImmSpan
from std.sys import size_of


union SearchError(Equatable, ImplicitlyCopyable, Writable):
    """The requested table exceeds the platform byte index range."""

    case table_too_large()


def _z_prefixes(
    n: Int, same: Some[def(Int, Int) -> Bool]
) raises SearchError -> List[Int]:
    if n > Int.max // size_of[Int]():
        raise SearchError.table_too_large()
    var lengths = List[Int](length=n, fill=0)
    if n:
        lengths[0] = n
    var left = 0
    var right = 0
    for i in range(1, n):
        var count = 0
        if i < right:
            count = min(right - i, lengths[i - left])
            if count < right - i:
                lengths[i] = count
                continue
        while count < n - i and same(count, i + count):
            count += 1
        lengths[i] = count
        if i + count > right:
            left = i
            right = i + count
    return lengths^


def z_array[
    T: AnyType
](
    data: ImmSpan[T, _], equal: Some[def(T, T) -> Bool]
) raises SearchError -> List[Int]:
    """Own the longest common prefix lengths of data with each suffix.

    For n symbols return n entries, first n when nonempty. Require stable
    equivalence. No element copies, mutation or retained borrows. O(1+n)
    work, at most 2(n-1) comparisons for n>0 and O(1) scratch beyond
    the result. Reject an unrepresentable result size before comparing.
    """

    def same(i: Int, j: Int) {data, equal} -> Bool:
        return equal(data[i], data[j])

    return _z_prefixes(len(data), same)


def z_array[T: Equatable](data: ImmSpan[T, _]) raises SearchError -> List[Int]:
    """As z_array(data,equal), using == as the equivalence relation."""
    return z_array(data, lambda a, b: a == b)
