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


def rotation_offsets[
    T: AnyType
](
    source: ImmSpan[T, _], target: ImmSpan[T, _], equal: Some[def(T, T) -> Bool]
) raises SearchError -> List[Int]:
    """Own all distinct left offsets that transform source to target.

    Require stable equivalence. Return increasing offsets in [0,n) for
    equal nonzero lengths, [0] for two empty inputs, none on mismatch.
    Check table size before comparisons. O(1+n) time and space, at most
    6n comparisons and no symbol copies or mutation. Retain no borrows.
    """
    var n = len(source)
    if n != len(target):
        return List[Int]()
    if n == 0:
        return [0]
    if n > (Int.max // size_of[Int]() + 1) // 3:
        raise SearchError.table_too_large()

    # Read target + source + source[:-1] without a separator. Matches
    # may extend past the target. Only their first n symbols matter.
    def same(i: Int, j: Int) {target, source, n, equal} -> Bool:
        if j < n:
            return equal(target[i], target[j])
        var right = j - n if j < 2 * n else j - 2 * n
        if i < n:
            return equal(target[i], source[right])
        var left = i - n if i < 2 * n else i - 2 * n
        return equal(source[left], source[right])

    var lengths = _z_prefixes(3 * n - 1, same)
    var offsets = List[Int]()
    for k in range(n):
        if lengths[n + k] >= n:
            offsets.append(k)
    return offsets^


def rotation_offsets[
    T: Equatable
](source: ImmSpan[T, _], target: ImmSpan[T, _]) raises SearchError -> List[Int]:
    """As rotation_offsets(source,target,equal), using == as equivalence."""
    return rotation_offsets(source, target, lambda a, b: a == b)
