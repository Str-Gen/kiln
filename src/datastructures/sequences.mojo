"""Subsequences and sequence alignment. See docs/sequences.md."""

from std.collections import ImmSpan
from std.sys import size_of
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
    case script_too_large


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


enum EditKind(Equatable, ImplicitlyCopyable, Writable):
    """Actions of a minimum-cost Levenshtein script."""

    case keep
    case replace
    case remove
    case insert


@fieldwise_init
struct EditStep(ImplicitlyCopyable):
    """An action at the original source and target cursors before it runs.

    Insert emits target[target] just before the source cursor, including
    at the end. Remove consumes only the source element. Keep and replace
    consume one element on each side, emitting the source or target
    respectively. Keep costs zero. All other actions cost one.
    """

    var kind: EditKind
    var source: Int
    var target: Int


def _script_capacity(m: Int, n: Int) raises SequenceError -> Int:
    if m > Int.max // size_of[EditStep]() - n:
        raise SequenceError.script_too_large
    return m + n


def _edit_crossing[T: Equatable](a: ImmSpan[T, _], b: ImmSpan[T, _]) -> Int:
    var mid = len(a) // 2
    var prefix = _edit_row[False](a[:mid], b)
    var suffix = _edit_row[True](a[mid:], b)
    var cut = 0
    var best = mid + suffix[len(b) - 1]
    for j in range(1, len(b) + 1):
        var right = suffix[len(b) - 1 - j] if j < len(b) else len(a) - mid
        var cost = prefix[j - 1] + right
        if cost < best:
            cut = j
            best = cost
    return cut


def _recover_edits[
    T: Equatable
](
    a: ImmSpan[T, _],
    b: ImmSpan[T, _],
    x: Int,
    y: Int,
    mut steps: List[EditStep],
):
    if not len(a):
        for j in range(len(b)):
            steps.append(EditStep(EditKind.insert, x, y + j))
    elif not len(b):
        for i in range(len(a)):
            steps.append(EditStep(EditKind.remove, x + i, y))
    elif len(a) == 1 or len(b) == 1:
        # Keep the first equal element if any, otherwise replace the first.
        var at = 0
        var kind = EditKind.replace
        for k in range(max(len(a), len(b))):
            if a[k if len(a) > 1 else 0] == b[k if len(b) > 1 else 0]:
                at = k
                kind = EditKind.keep
                break
        if len(a) == 1:
            for j in range(at):
                steps.append(EditStep(EditKind.insert, x, y + j))
            steps.append(EditStep(kind, x, y + at))
            for j in range(at + 1, len(b)):
                steps.append(EditStep(EditKind.insert, x + 1, y + j))
        else:
            for i in range(at):
                steps.append(EditStep(EditKind.remove, x + i, y))
            steps.append(EditStep(kind, x + at, y))
            for i in range(at + 1, len(a)):
                steps.append(EditStep(EditKind.remove, x + i, y + 1))
    else:
        var mid = len(a) // 2
        var cut = _edit_crossing(a, b)
        _recover_edits(a[:mid], b[:cut], x, y, steps)
        _recover_edits(a[mid:], b[cut:], x + mid, y + cut, steps)


def edit_script[
    T: Equatable
](source: ImmSpan[T, _], target: ImmSpan[T, _]) raises SequenceError -> List[
    EditStep
]:
    """Own a minimum unit-cost script from source to target, including keeps.

    Require stable equivalence. Empty operands need only insertions or
    removals. Two empty operands give []. Split the longer axis (source on
    ties) at midpoints throughout, taking the earliest minimizing cut on
    the opposite axis. A singleton keeps the first match or replaces the
    first element. For lengths m>=n in either order, use O(1+m+mn) time,
    O(n+log(m+1)) scratch and O(m+n) output. Reject an unrepresentable
    worst-case output reservation of m+n steps. No input copies, mutation
    or escaping references.
    """
    var steps = List[EditStep](
        capacity=_script_capacity(len(source), len(target))
    )
    if len(source) < len(target):
        _recover_edits(target, source, 0, 0, steps)
        for i in range(len(steps)):
            var step = steps[i]
            var kind = step.kind
            if kind == EditKind.insert:
                kind = EditKind.remove
            elif kind == EditKind.remove:
                kind = EditKind.insert
            steps[i] = EditStep(kind, step.target, step.source)
    else:
        _recover_edits(source, target, 0, 0, steps)
    return steps^
