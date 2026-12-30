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


# Below any distance. Survives adding one per step.
comptime _Absent = Int.min // 2


def _slide[
    T: Equatable
](a: ImmSpan[T, _], b: ImmSpan[T, _], var i: Int, k: Int) -> Int:
    # Follow equal items from row i on the diagonal of columns i-k.
    while i < len(a) and i - k < len(b) and a[i] == b[i - k]:
        i += 1
    return i


# A frontier cell costs a few times as much as one of a table. Fill the table
# once a frontier has visited this fraction of its size without an answer. The
# frontier's own bound then covers the table too.
comptime _Table = 32


@fieldwise_init
struct _Cost(ImplicitlyCopyable):
    # Without an answer the value is only an upper bound.
    var value: Int
    var known: Bool


def _unmatched[T: Equatable](a: ImmSpan[T, _], b: ImmSpan[T, _]) -> _Cost:
    # Fewest removals and insertions from a to b, both nonempty. For each
    # diagonal k = i-j keep the furthest row reached with exactly that
    # many steps. After c steps with p insertions k = c-2p, where p is at
    # most len(b) and the c-p removals at most len(a).
    var m = len(a)
    var n = len(b)
    var gap = m - n
    var rows: List[Int] = [_slide(a, b, 0, 0)]
    var work = List[Int]()
    var low = 0
    var cost = 0
    var visits = m // _Table * n
    while True:
        var at = gap - low
        if at >= 0 and at // 2 < len(rows) and at & 1 == 0:
            if rows[at // 2] == m:
                return _Cost(cost, True)
        if visits <= 0:
            return _Cost(m + n, False)
        cost += 1
        var first = max(-cost, cost - 2 * n)
        # Slot s holds diagonal first+2s. Its neighbors moved by half steps.
        var shift = (first - 1 - low) // 2
        work.clear()
        for s in range((min(cost, 2 * m - cost) - first) // 2 + 1):
            var k = first + 2 * s
            var removed = s + shift
            var i = rows[removed] + 1 if removed >= 0 else _Absent
            if removed + 1 < len(rows):
                i = max(i, rows[removed + 1])
            # Neighboring cells differ by one, so this end is also reached.
            i = min(i, min(m, n + k))
            work.append(_slide(a, b, i, k))
        visits -= len(work)
        swap(rows, work)
        low = first


def common_subsequence_length[
    T: Equatable
](a: ImmSpan[T, _], b: ImmSpan[T, _]) -> Int:
    """Maximum length of a subsequence common to a and b, zero if either is empty.

    Require stable equality. For lengths m,n with d items of a and b
    outside the subsequence take O(1+(1+d)*min(m,n)) time with unit
    equality cost and O(min(m,n,d)+1) scratch. So similar inputs are near
    linear and the worst case is O(1+mn). No mutation, copies or escaping
    borrows of elements.
    """
    if not len(a) or not len(b):
        return 0
    var unmatched: Int
    if len(a) < len(b):
        unmatched = _settle[False](b, a, _unmatched(b, a))
    else:
        unmatched = _settle[False](a, b, _unmatched(a, b))
    return (len(a) - unmatched + len(b)) // 2


def lcs_length[T: Equatable](a: ImmSpan[T, _], b: ImmSpan[T, _]) -> Int:
    """Textbook name (CLRS 14.4) for common_subsequence_length."""
    return common_subsequence_length(a, b)


@fieldwise_init
struct _Row(Movable):
    # Costs at consecutive columns, starting at one.
    var costs: List[Int]
    var first: Int


def _band_row[
    T: Equatable, //, replace: Bool, reverse: Bool
](a: ImmSpan[T, _], b: ImmSpan[T, _], over: Int, under: Int) -> _Row:
    # Costs from the start to row len(a), at columns from i-over to i+under
    # in each row i. Read both inputs backwards in reverse. A cost is exact
    # if some best path to it stays between these diagonals, otherwise it
    # can only be too large. Without replacements store cost-i-j, so a step
    # is free and a match gains two.
    comptime outside = Int.max // 2
    var n = len(b)
    var costs = List[Int](length=min(n, under) + 1, fill=0)
    comptime if replace:
        for j in range(len(costs)):
            costs[j] = j
    var first = 0
    for i in range(1, len(a) + 1):
        ref item = a[len(a) - i if reverse else i - 1]
        var low = max(0, i - over)
        var size = min(n, i + under) - low + 1
        # Once it leaves column zero the band moves by one column per row.
        var shift = low - first
        if shift + size > len(costs):
            costs.append(outside)
        var diagonal = costs[0]
        var left = outside
        if low == 0:
            comptime if replace:
                costs[0] = i
            left = costs[0]
        var base = n - low if reverse else low - 1
        for s in range(Int(low == 0), size):
            var above = costs[s + shift]
            var matched = item == b[base - s if reverse else base + s]
            comptime if replace:
                left = diagonal if matched else 1 + min(
                    diagonal, min(left, above)
                )
            else:
                left = diagonal - 2 if matched else min(left, above)
            costs[s] = left
            diagonal = above
        costs.shrink(size)
        first = low
    comptime if not replace:
        for s in range(len(costs)):
            costs[s] += len(a) + first + s
    return _Row(costs^, first)


def _settle[
    T: Equatable, //, replace: Bool
](a: ImmSpan[T, _], b: ImmSpan[T, _], cost: _Cost) -> Int:
    # The exact cost, if the given bound holds. Else some larger value.
    if cost.known:
        return cost.value
    var gap = len(a) - len(b)
    var row = _band_row[replace, False](
        a, b, (cost.value + gap) // 2, (cost.value - gap) // 2
    )
    return row.costs[len(b) - row.first]


@fieldwise_init
struct _Cut(ImplicitlyCopyable):
    var at: Int
    var before: Int
    var after: Int


def _crossing[
    T: Equatable, //, replace: Bool
](a: ImmSpan[T, _], b: ImmSpan[T, _], cost: Int) -> _Cut:
    # The first column where a path of the least cost crosses the middle
    # row, and the cost on either side. Any upper bound on that cost will
    # do, since it only widens the band. A path that visits diagonal k costs
    # at least |k| before and |len(a)-len(b)-k| after, which bounds k.
    # Release both rows before descending to either child.
    var mid = len(a) // 2
    var gap = len(a) - len(b)
    var over = (cost + gap) // 2
    var under = (cost - gap) // 2
    var prefix = _band_row[replace, False](a[:mid], b, over, under)
    var suffix = _band_row[replace, True](a[mid:], b, over, under)
    var last = len(b) - suffix.first
    var best = _Cut(0, Int.max // 2, 0)
    for j in range(
        max(prefix.first, last - len(suffix.costs) + 1),
        min(prefix.first + len(prefix.costs) - 1, last) + 1,
    ):
        var before = prefix.costs[j - prefix.first]
        var after = suffix.costs[last - j]
        if before + after < best.before + best.after:
            best = _Cut(j, before, after)
    return best


def _recover_common[
    T: Equatable, //, swap: Bool
](
    a: ImmSpan[T, _],
    b: ImmSpan[T, _],
    var lo: Int,
    var hi: Int,
    start: Int,
    stop: Int,
    var cost: Int,
    mut result: List[Tuple[Int, Int]],
):
    # Only split the stack on a proper cut of the shorter axis.
    while cost and hi - lo > 1 and stop - start > 1:
        var middle = lo + (hi - lo) // 2
        var crossing = _crossing[False](a[lo:hi], b[start:stop], cost)
        var cut = start + crossing.at
        if cut == start:
            lo = middle
            cost = crossing.after
        elif cut == stop:
            hi = middle
            cost = crossing.before
        else:
            _recover_common[swap](
                a, b, lo, middle, start, cut, crossing.before, result
            )
            _recover_common[swap](
                a, b, middle, hi, cut, stop, crossing.after, result
            )
            return
    for i in range(lo, hi):
        for j in range(start + i - lo if cost == 0 else start, stop):
            if a[i] == b[j]:
                comptime if swap:
                    result.append((j, i))
                else:
                    result.append((i, j))
                if cost == 0:
                    break
                return


def longest_common_subsequence[
    T: Equatable
](a: ImmSpan[T, _], b: ImmSpan[T, _]) -> List[Tuple[Int, Int]]:
    """Own strictly increasing pairs (index into a, index into b) of equal items.

    Return [] for either empty operand. Split the longer input (a on ties)
    at its midpoint, taking the earliest optimal cut of the other sequence.
    Recurse on those same axes. Singletons take the earliest match.
    Require stable equality. For sizes m>=n in either order with d items
    unpaired take O(1+m*(1+min(n,d))) time at unit equality cost, O(1+mn)
    at worst. Use O(min(n,d)+log(m+1)) scratch including recursion and
    O(L) output for L pairs. No input copies, mutation or retained borrows.
    """
    var result = List[Tuple[Int, Int]]()
    if len(a) and len(b):
        if len(a) < len(b):
            _recover_common[True](
                b, a, 0, len(b), 0, len(a), _unmatched(b, a).value, result
            )
        else:
            _recover_common[False](
                a, b, 0, len(a), 0, len(b), _unmatched(a, b).value, result
            )
    return result^


enum SequenceError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid sequence alignment arguments."""

    case negative_cutoff
    case script_too_large


def _edit_distance[
    T: Equatable
](a: ImmSpan[T, _], b: ImmSpan[T, _], limit: Int) -> _Cost:
    # The least number of edits, or limit+1 if there are more.
    # Require 0 < len(b) <= len(a) <= len(b)+limit and limit <= len(a). For
    # each diagonal k = i-j keep the furthest row reached within that many
    # edits. Skip diagonals too far from the last one to end in time.
    var m = len(a)
    var n = len(b)
    var gap = m - n
    var rows: List[Int] = [_slide(a, b, 0, 0)]
    var work = List[Int]()
    var low = 0
    var visits = m // _Table * n
    if limit <= m // 4:
        # The whole frontier is no larger than a fraction of the table.
        visits = Int.max
    for cost in range(limit + 1):
        var at = gap - low
        if 0 <= at < len(rows) and rows[at] == m:
            return _Cost(cost, True)
        if cost == limit:
            break
        if visits <= 0:
            return _Cost(limit, False)
        var spare = limit - cost - 1
        var first = max(-cost - 1, gap - spare)
        var shift = first - low
        work.clear()
        for s in range(min(cost + 1, gap + spare) - first + 1):
            var k = first + s
            var same = s + shift
            var i = rows[same - 1] + 1 if same > 0 else _Absent
            if 0 <= same < len(rows):
                i = max(i, rows[same] + 1)
            if same + 1 < len(rows):
                i = max(i, rows[same + 1])
            # Neighboring cells differ by at most one, so this end counts.
            i = min(i, min(m, n + k))
            work.append(_slide(a, b, i, k))
        visits -= len(work)
        swap(rows, work)
        low = first
    return _Cost(limit + 1, True)


def levenshtein_distance[
    T: Equatable
](a: ImmSpan[T, _], b: ImmSpan[T, _]) -> Int:
    """Minimum unit-cost insertions, deletions and substitutions from a to b.

    For lengths m,n return at most max(m,n), the other length if either
    is empty. Require stable equivalence. For distance d take
    O(1+(1+d)*min(m,n)) time with constant-time equality, O(1+mn) at worst,
    and O(min(m,n,d)+1) scratch. No input copies, mutation or retained
    references. Elements are the units (bytes for byte spans).
    """
    var m = max(len(a), len(b))
    if not len(b) or not len(a):
        return m
    if len(b) > len(a):
        return _settle[True](b, a, _edit_distance(b, a, m))
    return _settle[True](a, b, _edit_distance(a, b, m))


def levenshtein_within[
    T: Equatable
](
    a: ImmSpan[T, _], b: ImmSpan[T, _], cutoff: Int
) raises SequenceError -> Optional[Int]:
    """Return exact Levenshtein distance if <= cutoff, otherwise None.

    Reject negative cutoffs even for empty operands. As for
    levenshtein_distance, assume stable equivalence and use the length
    of the other input against an empty span. With n the smaller length
    and k the lesser of cutoff and the distance, take O(1+n*(1+k))
    worst-case time and O(min(n,cutoff)+1) scratch. A length gap above cutoff
    costs O(1). No input mutation, element copies or escaping borrows.
    """
    if cutoff < 0:
        raise SequenceError.negative_cutoff
    var m = max(len(a), len(b))
    var n = min(len(a), len(b))
    if m - n > cutoff:
        return None
    if n == 0:
        return m
    var limit = min(cutoff, m)
    var distance: Int
    if len(a) < len(b):
        distance = _settle[True](b, a, _edit_distance(b, a, limit))
    else:
        distance = _settle[True](a, b, _edit_distance(a, b, limit))
    if distance > limit:
        return None
    return distance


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


def _recover_edits[
    T: Equatable
](
    a: ImmSpan[T, _],
    b: ImmSpan[T, _],
    x: Int,
    y: Int,
    cost: Int,
    mut steps: List[EditStep],
):
    if cost == 0:
        for i in range(len(a)):
            steps.append(EditStep(EditKind.keep, x + i, y + i))
    elif not len(a):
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
        var cut = _crossing[True](a, b, cost)
        _recover_edits(a[:mid], b[: cut.at], x, y, cut.before, steps)
        _recover_edits(
            a[mid:], b[cut.at :], x + mid, y + cut.at, cut.after, steps
        )


def _edit_bound[T: Equatable](a: ImmSpan[T, _], b: ImmSpan[T, _]) -> Int:
    # Zero only for equal inputs. Require len(a) >= len(b).
    if not len(b):
        return len(a)
    return _edit_distance(a, b, len(a)).value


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
    first element. For lengths m>=n in either order and distance d, use
    O(1+m*(1+min(n,d))) time, O(1+m+mn) at worst, O(min(n,d)+log(m+1))
    scratch and O(m+n) output. Reject an unrepresentable
    worst-case output reservation of m+n steps. No input copies, mutation
    or escaping references.
    """
    var steps = List[EditStep](
        capacity=_script_capacity(len(source), len(target))
    )
    if len(source) < len(target):
        _recover_edits(target, source, 0, 0, _edit_bound(target, source), steps)
        for i in range(len(steps)):
            var step = steps[i]
            var kind = step.kind
            if kind == EditKind.insert:
                kind = EditKind.remove
            elif kind == EditKind.remove:
                kind = EditKind.insert
            steps[i] = EditStep(kind, step.target, step.source)
    else:
        _recover_edits(source, target, 0, 0, _edit_bound(source, target), steps)
    return steps^
