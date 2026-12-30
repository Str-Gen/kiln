"""Contiguous partitions and sequence paths. See docs/partitions.md."""

from std.collections import ImmSpan
from std.math import inf, isfinite
from std.memory import bitcast
from std.sys import size_of
from .statistics import _advance


union PartitionError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid segment count, data or unrepresentable result."""

    case invalid_count()
    case nonfinite_value(Int)
    case cost_overflow()
    case table_too_large()
    case negative_jump(Int)


@fieldwise_init
struct ErrorPartition(Copyable, Movable):
    """Rounded sum of squared residuals and owned exclusive segment ends.

    Start at zero and end at len(values). Copying takes linear time and
    space in the number of segments. Moving is constant-time.
    """

    var error: Float64
    var ends: List[Int]


def squared_error_partition(
    values: ImmSpan[Float64, _], k: Int
) raises PartitionError -> ErrorPartition:
    """Fit exactly k nonempty constant segments by least squares.

    Require finite values and 1<=k<=n, or k=n=0 for an empty zero-cost
    result. Minimize computed binary64 costs, choosing the earliest last
    cut on ties. Near ties or underflow can change the real optimum.
    Reject counts beyond 2**53, unrepresentable allocation sizes, and
    a nonfinite minimum. No input mutation or escaping borrows.
    With w=n-k+1 take O(1+n+(k-1)*w*w) time, O(k*w) scratch and
    O(k) output. Use --fp-mode contract=off.
    """
    var n = len(values)
    if k < 0 or k > n or (n > 0 and k == 0):
        raise PartitionError.invalid_count()
    if not n:
        return ErrorPartition(0, List[Int]())
    var width = n - k + 1
    if n > (1 << 53) or k > Int.max // size_of[Int]() // width:
        raise PartitionError.table_too_large()
    var peak = Float64(0)
    for i in range(n):
        if not isfinite(values[i]):
            raise PartitionError.nonfinite_value(i)
        peak = max(peak, abs(values[i]))
    # Lift tiny data by an exact power of two before squaring. Even at
    # the threshold the largest scaled magnitude stays below 2**400.
    var scale = Float64(1)
    if peak < bitcast[.float64](UInt64(623) << 52):
        scale = bitcast[.float64](UInt64(1823) << 52)
    var cuts = List[Int](length=k * width, fill=0)
    var prev = List[Float64](length=width, fill=inf[.float64]())
    var row = List[Float64](length=width, fill=inf[.float64]())
    prev[0] = 0
    for part in range(k):
        for j in range(width):
            row[j] = inf[.float64]()
        # After part segments the consumed length is part+left.
        # Extend the next segment through part+right inclusive.
        for left in range(1 if part == 0 else width):
            if not isfinite(prev[left]):
                continue
            var anchor = values[part + left] * scale
            var offset = Float64(0)
            var residual = Float64(0)
            for right in range(left, width):
                if right > left:
                    _ = _advance(
                        right - left + 1,
                        values[part + right] * scale,
                        anchor,
                        offset,
                        residual,
                    )
                var cost = prev[left] + residual
                if not isfinite(cost):
                    break
                if cost < row[right]:
                    row[right] = cost
                    cuts[part * width + right] = left
        swap(row, prev)
    if not isfinite(prev[width - 1]):
        raise PartitionError.cost_overflow()
    var ends = List[Int](length=k, fill=0)
    var slot = width - 1
    for part in range(k - 1, -1, -1):
        ends[part] = part + slot + 1
        slot = cuts[part * width + slot]
    return ErrorPartition(prev[width - 1] / scale / scale, ends^)


@fieldwise_init
struct _StartRun(TrivialRegisterPassable):
    # Starts first, first + gap, ... of suffix palindromes in one prefix.
    # Each one lies gap after the next smaller start of a palindrome.
    var first: Int
    var gap: Int
    var count: Int

    def last(self) -> Int:
        return self.first + (self.count - 1) * self.gap


def _add_run(mut runs: List[_StartRun], run: _StartRun):
    # Adjacent runs with one gap continue the same progression.
    if runs and runs[len(runs) - 1].gap == run.gap:
        runs[len(runs) - 1].count += run.count
    else:
        runs.append(run)


def _extend_runs[
    T: Equatable
](
    data: ImmSpan[T, _],
    end: Int,
    runs: List[_StartRun],
    mut out: List[_StartRun],
):
    # From all palindromes ending just before end, find those ending at it.
    # The elements before the starts of one run are equal, so they extend
    # together. Then only the first start of a run can see its gap change.
    out.clear()
    # No start precedes the first. This gap is larger than any real one.
    var previous = -end - 2
    for run in runs:
        if run.first == 0 or data[run.first - 1] != data[end]:
            continue
        var first = run.first - 1
        if first - previous == run.gap:
            _add_run(out, _StartRun(first, run.gap, run.count))
        else:
            _add_run(out, _StartRun(first, first - previous, 1))
            if run.count > 1:
                _add_run(
                    out, _StartRun(first + run.gap, run.gap, run.count - 1)
                )
        previous = run.last() - 1
    if end and data[end - 1] == data[end]:
        _add_run(out, _StartRun(end - 1, end - 1 - previous, 1))
        previous = end - 1
    _add_run(out, _StartRun(end, end - previous, 1))


def palindrome_partition[T: Equatable](data: ImmSpan[T, _]) -> List[Int]:
    """Own exclusive ends of a minimum partition into nonempty palindromes.

    Start at zero. Empty returns []. Choose the earliest last cut on ties
    at each prefix. Require stable equivalence. O(1+n log(n+1)) worst-case
    work at unit equality cost and O(n) scratch and output. No element copies,
    input mutation or escaping borrows.
    """
    var n = len(data)
    # A plan pairs a piece count with the start of its last piece. Smaller
    # counts win, then smaller starts. Entry i covers the first i elements.
    var counts = List[Int](length=n + 1, fill=0)
    var cuts = List[Int](length=n + 1, fill=0)
    # Best plan over a run, stored at the start just before the run. The
    # run with one start less was stored there gap elements ago.
    var run_counts = List[Int](length=n, fill=0)
    var run_cuts = List[Int](length=n, fill=0)
    var runs = List[_StartRun]()
    var next_runs = List[_StartRun]()
    for end in range(n):
        _extend_runs(data, end, runs, next_runs)
        swap(runs, next_runs)
        var best = Int.max
        var cut = 0
        for run in runs:
            var start = run.last()
            var count = counts[start] + 1
            var before = run.first - run.gap
            if run.count > 1 and run_counts[before] <= count:
                # Stored starts are smaller, so they also win ties.
                count = run_counts[before]
                start = run_cuts[before]
            if before >= 0:
                run_counts[before] = count
                run_cuts[before] = start
            if count < best:
                best = count
                cut = start
        counts[end + 1] = best
        cuts[end + 1] = cut
    var ends = List[Int]()
    var stop = n
    while stop:
        ends.append(stop)
        stop = cuts[stop]
    ends.reverse()
    return ends^


def _radii[
    T: Equatable, //, even: Bool
](data: ImmSpan[T, _], mut radii: List[Int]):
    # [i-r,i+r+middle) is centered at i or in the gap before it.
    comptime middle = 0 if even else 1
    var lo = 0
    var hi = 0
    for i in range(len(data)):
        var r = 0
        if i < hi:
            var inside = hi - i - middle
            r = min(radii[lo + inside], inside)
        while (
            r < i
            and r < len(data) - i - middle
            and data[i - r - 1] == data[i + r + middle]
        ):
            r += 1
        radii[i] = r
        if i + r + middle > hi:
            lo = i - r
            hi = i + r + middle


def longest_palindromic_substring[
    T: Equatable
](data: ImmSpan[T, _]) -> Tuple[Int, Int]:
    """Return [start,stop) of a longest contiguous palindrome, earliest on ties.

    Empty returns (0,0). Compare original elements, including arbitrary
    bytes, by stable equivalence. No sentinel or decoding. O(1+n) time
    at unit equality cost and O(n) scratch. No mutation, element copies
    or escaping references.
    """
    var radii = List[Int](length=len(data), fill=0)
    var first = 0
    var size = 0
    comptime for even in [False, True]:
        _radii[even](data, radii)
        for i in range(len(data)):
            var count = 2 * radii[i] + (0 if even else 1)
            if count > size:
                size = count
                first = i - radii[i]
    return (first, first + size)


def minimum_jump_path(
    limits: ImmSpan[Int, _]
) raises PartitionError -> Optional[List[Int]]:
    """Own a shortest path from zero to the last position, endpoints included.

    At i allow any forward jump of 1 through limits[i]. Reject the first
    negative entry even if unreachable. Empty input and no route give
    None. A singleton gives [0]. Prefer the first predecessor in ascending
    breadth-first order. O(1+n) time and O(n) scratch and output.
    No mutation, partial result or retained borrow.
    """
    for i in range(len(limits)):
        if limits[i] < 0:
            raise PartitionError.negative_jump(i)
    if not len(limits):
        return None
    var last = len(limits) - 1
    var parents = List[Int]()
    parents.append(-1)
    var i = 0
    while i < len(parents):
        # Check before adding. This also handles a direct jump of Int.max.
        if limits[i] >= last - i:
            var path = List[Int]()
            if i != last:
                path.append(last)
            while i >= 0:
                path.append(i)
                i = parents[i]
            path.reverse()
            return Optional[List[Int]](path^)
        var reach = i + limits[i]
        while len(parents) <= reach:
            parents.append(i)
        i += 1
    return None
