"""Subsequences and sequence alignment. See docs/sequences.md."""

from std.collections import ImmSpan
from .bounds import _ascending, _bound_index


def _tails[
    T: AnyType, //, ties: Bool, witness: Bool
](data: ImmSpan[T, _], less: Some[def(T, T) -> Bool]) -> List[Int]:
    var ends = List[Int]()
    var parent = List[Int]()
    comptime if witness:
        parent = List[Int](capacity=len(data))

    def before(left: Int, right: Int) {data, less} -> Bool:
        comptime if ties:
            return not less(data[right], data[left])
        else:
            return less(data[left], data[right])

    for i in range(len(data)):
        var at = _bound_index(Span(ends), i, before)
        comptime if witness:
            parent.append(ends[at - 1] if at else -1)
        if at == len(ends):
            ends.append(i)
        else:
            ends[at] = i
    comptime if witness:
        # The final representatives need not form a single chain.
        if len(ends):
            var last = ends[len(ends) - 1]
            for k in range(len(ends) - 1, -1, -1):
                ends[k] = last
                last = parent[last]
    return ends^


def longest_increasing_subsequence[
    T: AnyType, //, nondecreasing: Bool = False
](data: ImmSpan[T, _], less: Some[def(T, T) -> Bool]) -> List[Int]:
    """Own increasing indices of a longest strictly increasing subsequence.

    Supply a stable strict weak order. Set nondecreasing to allow ties.
    Tail replacement favors the newest equivalent representative in
    strict mode. Empty input gives []. O(1+n log(L+1)) comparisons and
    work at unit comparison cost, O(n) scratch and O(L) output for
    length L. No element copies, mutation or retained borrows.
    """
    return _tails[nondecreasing, True](data, less)


def longest_increasing_subsequence[
    T: Comparable, //, nondecreasing: Bool = False
](data: ImmSpan[T, _],) -> List[Int]:
    """As the comparator overload using <, including its order requirements."""
    return longest_increasing_subsequence[nondecreasing](data, _ascending[T])


def increasing_subsequence_length[
    T: AnyType, //, nondecreasing: Bool = False
](data: ImmSpan[T, _], less: Some[def(T, T) -> Bool]) -> Int:
    """Return the maximum length L under the same subsequence order.

    Require a stable strict weak order. Allow ties only if nondecreasing.
    Empty returns zero. O(1+n log(L+1)) comparisons and work at unit
    comparison cost, O(L) scratch. No mutation, copies or escaping borrows.
    """
    return len(_tails[nondecreasing, False](data, less))


def increasing_subsequence_length[
    T: Comparable, //, nondecreasing: Bool = False
](data: ImmSpan[T, _],) -> Int:
    """As the comparator overload using <, including its order requirements."""
    return increasing_subsequence_length[nondecreasing](data, _ascending[T])
