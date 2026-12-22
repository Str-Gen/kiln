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


def _lcs_row[
    T: Equatable, //, reverse: Bool
](a: ImmSpan[T, _], b: ImmSpan[T, _]) -> List[Int]:
    # Cell j represents the first j+1 columns in traversal order.
    var row = List[Int](length=len(b), fill=0)
    for i in range(len(a)):
        var ai = len(a) - 1 - i if reverse else i
        var diagonal = 0
        var left = 0
        for j in range(len(b)):
            var bj = len(b) - 1 - j if reverse else j
            var above = row[j]
            left = diagonal + 1 if a[ai] == b[bj] else max(left, above)
            row[j] = left
            diagonal = above
    return row^


def common_subsequence_length[
    T: Equatable
](a: ImmSpan[T, _], b: ImmSpan[T, _]) -> Int:
    """Maximum length of a subsequence common to a and b, zero if either is empty.

    Require stable equality. For lengths m,n take O(1+mn) time with unit
    equality cost and O(min(m,n)) scratch. No mutation, copies or escaping
    borrows of elements.
    """
    if not len(a) or not len(b):
        return 0
    if len(a) < len(b):
        return _lcs_row[False](b, a)[len(a) - 1]
    return _lcs_row[False](a, b)[len(b) - 1]


def _crossing[T: Equatable](a: ImmSpan[T, _], b: ImmSpan[T, _]) -> Int:
    # Release both rows before descending to either child.
    var mid = len(a) // 2
    var prefix = _lcs_row[False](a[:mid], b)
    var suffix = _lcs_row[True](a[mid:], b)
    var at = 0
    var best = suffix[len(b) - 1]
    for j in range(1, len(b) + 1):
        var value = prefix[j - 1]
        if j < len(b):
            value += suffix[len(b) - 1 - j]
        if value > best:
            at = j
            best = value
    return at


def _recover_common[
    T: Equatable, //, swap: Bool
](
    a: ImmSpan[T, _],
    b: ImmSpan[T, _],
    var lo: Int,
    var hi: Int,
    start: Int,
    stop: Int,
    mut result: List[Tuple[Int, Int]],
):
    # Only split the stack on a proper cut of the shorter axis.
    while hi - lo > 1 and stop - start > 1:
        var middle = lo + (hi - lo) // 2
        var cut = start + _crossing(a[lo:hi], b[start:stop])
        if cut == start:
            lo = middle
        elif cut == stop:
            hi = middle
        else:
            _recover_common[swap](a, b, lo, middle, start, cut, result)
            _recover_common[swap](a, b, middle, hi, cut, stop, result)
            return
    for i in range(lo, hi):
        for j in range(start, stop):
            if a[i] == b[j]:
                comptime if swap:
                    result.append((j, i))
                else:
                    result.append((i, j))
                return


def longest_common_subsequence[
    T: Equatable
](a: ImmSpan[T, _], b: ImmSpan[T, _]) -> List[Tuple[Int, Int]]:
    """Own strictly increasing pairs (index into a, index into b) of equal items.

    Return [] for either empty operand. Split the longer input (a on ties)
    at its midpoint, taking the earliest optimal cut of the other sequence.
    Recurse on those same axes. Singletons take the earliest match.
    Require stable equality. For sizes m,n take O(1+mn) time at unit
    equality cost, O(min(m,n)) scratch including recursion, O(L) output
    for L pairs. No input copies, mutation or retained borrows.
    """
    var result = List[Tuple[Int, Int]]()
    if len(a) and len(b):
        if len(a) < len(b):
            _recover_common[True](b, a, 0, len(b), 0, len(a), result)
        else:
            _recover_common[False](a, b, 0, len(a), 0, len(b), result)
    return result^


enum SequenceError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid sequence alignment arguments."""

    case negative_cutoff


def _edit_row[
    T: Equatable, //, reverse: Bool
](a: ImmSpan[T, _], b: ImmSpan[T, _]) -> List[Int]:
    # The zero column is implicit. This also avoids len(b)+1.
    var row = List[Int](capacity=len(b))
    for j in range(len(b)):
        row.append(j + 1)
    for i in range(len(a)):
        var ai = len(a) - 1 - i if reverse else i
        var left = i + 1
        var diagonal = i
        for j in range(len(b)):
            var bj = len(b) - 1 - j if reverse else j
            var above = row[j]
            left = diagonal if a[ai] == b[bj] else 1 + min(
                diagonal, min(left, above)
            )
            row[j] = left
            diagonal = above
    return row^


def levenshtein_distance[
    T: Equatable
](a: ImmSpan[T, _], b: ImmSpan[T, _]) -> Int:
    """Minimum unit-cost insertions, deletions and substitutions from a to b.

    For lengths m,n return at most max(m,n), the other length if either
    is empty. Require stable equivalence. O(1+mn) time with constant-time
    equality and O(min(m,n)) scratch. No input copies, mutation or retained
    references. Elements are the units (bytes for byte spans).
    """
    if not len(b) or not len(a):
        return max(len(a), len(b))
    if len(b) > len(a):
        return _edit_row[False](b, a)[len(a) - 1]
    return _edit_row[False](a, b)[len(b) - 1]


def _band_distance[
    T: Equatable
](a: ImmSpan[T, _], b: ImmSpan[T, _], k: Int) -> Optional[Int]:
    # 0 <= k < len(a), 0 < len(b) <= len(a) <= len(b)+k.
    var n = len(b)
    var width = 2 * k + 1 if k < n // 2 else n
    var prev = List[Int](length=width, fill=0)
    var row = List[Int](length=width, fill=0)
    var start = 1
    var end = min(n, k)
    for j in range(end):
        prev[j] = j + 1
    var outside = k + 1
    for ix in range(len(a)):
        var i = ix + 1
        var lo = max(1, i - k)
        var hi = min(n, i)
        hi += min(k, n - hi)
        var left = min(i, outside) if lo == 1 else outside
        var diagonal = i - 1 if lo == 1 else prev[lo - 1 - start]
        var best = left
        for slot in range(hi - lo + 1):
            var j = lo + slot
            var above = prev[j - start] if j <= end else outside
            if a[ix] == b[j - 1]:
                left = diagonal
            else:
                left = 1 + min(k, min(diagonal, min(left, above)))
            row[slot] = left
            best = min(best, left)
            diagonal = above
        if best > k:
            return None
        swap(row, prev)
        start = lo
        end = hi
    var distance = prev[n - start]
    if distance > k:
        return None
    return Optional[Int](distance)


def levenshtein_within[
    T: Equatable
](
    a: ImmSpan[T, _], b: ImmSpan[T, _], cutoff: Int
) raises SequenceError -> Optional[Int]:
    """Return exact Levenshtein distance if <= cutoff, otherwise None.

    Reject negative cutoffs even for empty operands. As for
    levenshtein_distance, assume stable equivalence and use the length
    of the other input against an empty span. With m the larger length,
    n the smaller and k=cutoff, take O(1+m*min(n,1+k)) worst-case time
    and O(min(n,1+k)) scratch. A length gap above k costs O(1). No input
    mutation, element copies or escaping borrows.
    """
    if cutoff < 0:
        raise SequenceError.negative_cutoff
    var m = max(len(a), len(b))
    var n = min(len(a), len(b))
    if m - n > cutoff:
        return None
    if cutoff >= m:
        return Optional[Int](levenshtein_distance(a, b))
    if len(a) < len(b):
        return _band_distance(b, a, cutoff)
    return _band_distance(a, b, cutoff)
