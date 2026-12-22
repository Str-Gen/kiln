"""Timing partition recovery and separate witness validation."""

from std.testing import assert_equal, assert_true
from std.benchmark import keep, black_box
from std.math import inf
from std.time import perf_counter_ns
from datastructures import (
    minimum_jump_path,
    longest_palindromic_substring,
    palindrome_partition,
    squared_error_partition,
    ErrorPartition,
)
from timing import header, report


def _signal(n: Int, v: Int) -> List[Float64]:
    var a = List[Float64](capacity=n)
    var state = UInt64(20261222 + 17 * v)
    for i in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        a.append(Float64(Int(state >> 59) - 16 + 8 * (i % 73 // 19)))
    return a^


def _reference(values: List[Float64], k: Int) -> Float64:
    # Bounded integer samples keep all the prefix terms exact.
    var sums = List[Int](length=len(values) + 1, fill=0)
    var squares = sums.copy()
    for i in range(len(values)):
        var v = Int(values[i])
        sums[i + 1] = sums[i] + v
        squares[i + 1] = squares[i] + v * v
    var best = List[Float64](length=len(values) + 1, fill=inf[.float64]())
    best[0] = 0
    for p in range(1, k + 1):
        for stop in range(len(values) - k + p, p - 1, -1):
            var low = inf[.float64]()
            for start in range(p - 1, stop):
                var total = sums[stop] - sums[start]
                var second = squares[stop] - squares[start]
                var num = second * (stop - start) - total * total
                low = min(
                    low, best[start] + Float64(num) / Float64(stop - start)
                )
            best[stop] = low
        best[p - 1] = inf[.float64]()
    return best[len(values)]


def _fit_score(x: List[Float64], fit: ErrorPartition, k: Int) raises -> Int:
    var start = 0
    var cost = Float64(0)
    assert_equal(len(fit.ends), k)
    for stop in fit.ends:
        assert_true(start < stop and stop <= len(x))
        var mean = Float64(0)
        for i in range(start, stop):
            mean += x[i]
        mean /= Float64(stop - start)
        for i in range(start, stop):
            var delta = x[i] - mean
            cost += delta * delta
        start = stop
    assert_equal(start, len(x))
    assert_true(abs(cost - fit.error) <= 2e-12 * max(Float64(1), cost))
    return Int(fit.error * 256) + fit.ends[0]


def _fit(n: Int, k: Int, label: StringSpan) raises:
    var inputs = List[List[Float64]]()
    var plans = List[ErrorPartition]()
    for v in range(2):
        var x = _signal(n, v)
        var fit = squared_error_partition(x, k)
        var expected = _reference(x, k)
        assert_true(
            abs(fit.error - expected) <= 2e-12 * max(Float64(1), expected)
        )
        _ = _fit_score(x, fit, k)
        inputs.append(x^)
        plans.append(fit^)
    var w = n - k + 1
    var turns = max(2, min(4096, 262144 // (n + (k - 1) * w * w)))
    comptime for validate in [False, True]:
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for i in range(turns):
                ref data = inputs[i % 2]
                keep(data)
                comptime if validate:
                    check += _fit_score(data, plans[i % 2], k)
                else:
                    var fit = squared_error_partition(black_box(data[:]), k)
                    keep(fit)
                    check += Int(fit.error * 256) + fit.ends[0]
            report(
                label,
                n,
                "check" if validate else "plan",
                sample,
                turns,
                perf_counter_ns() - start,
                check,
            )


def _symbols(n: Int, mode: Int, v: Int) -> List[Int]:
    var a = List[Int]()
    var state = UInt64(20261222 + 17 * v)
    for i in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        var item = Int(state >> 62)
        if mode == 1:
            item = v
        elif mode == 2:
            item = (i + v) % 2
        elif mode == 3:
            item = i + v
        a.append(item)
    return a^


def _center_cover(x: List[Int]) -> Int:
    var dp = List[Int](length=len(x) + 1, fill=len(x))
    dp[0] = 0
    for axis in range(2 * len(x) - 1):
        var lo = axis // 2
        var hi = axis - lo
        while lo >= 0 and hi < len(x) and x[lo] == x[hi]:
            dp[hi + 1] = min(dp[hi + 1], dp[lo] + 1)
            lo -= 1
            hi += 1
    return dp[len(x)]


def _check_pal(x: List[Int], ends: List[Int]) raises -> Int:
    var start = 0
    for stop in ends:
        assert_true(start < stop and stop <= len(x))
        for i in range((stop - start) // 2):
            assert_equal(x[start + i], x[stop - 1 - i])
        start = stop
    assert_equal(start, len(x))
    return len(ends)


def _pal(n: Int, mode: Int, label: StringSpan) raises:
    var inputs = List[List[Int]]()
    var plans = List[List[Int]]()
    for v in range(2):
        var x = _symbols(n, mode, v)
        var ends = palindrome_partition(x)
        assert_equal(_check_pal(x, ends), _center_cover(x))
        inputs.append(x^)
        plans.append(ends^)
    var turns = max(2, min(4096, 262144 // n // n))
    comptime for validate in [False, True]:
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for i in range(turns):
                ref data = inputs[i % 2]
                keep(data)
                comptime if validate:
                    check += _check_pal(data, plans[i % 2])
                else:
                    var answer = palindrome_partition(black_box(data[:]))
                    keep(answer)
                    check += len(answer)
            report(
                label,
                n,
                "check" if validate else "plan",
                sample,
                turns,
                perf_counter_ns() - start,
                check,
            )


def _longest_model(data: List[Int], mode: Int) -> Tuple[Int, Int]:
    if mode == 1:
        return (0, len(data))
    if mode == 2:
        return (0, len(data) - 1 + len(data) % 2)
    if mode == 3:
        return (0, 1)
    var first = 0
    var best = 0
    for axis in range(2 * len(data) - 1):
        var lo = axis // 2
        var hi = axis - lo
        while lo >= 0 and hi < len(data) and data[lo] == data[hi]:
            if hi - lo + 1 > best:
                best = hi - lo + 1
                first = lo
            lo -= 1
            hi += 1
    return (first, first + best)


def _longest_check(data: List[Int], lo: Int, hi: Int) raises -> Int:
    assert_true(0 <= lo and lo < hi and hi <= len(data))
    for j in range((hi - lo) // 2):
        assert_equal(data[lo + j], data[hi - 1 - j])
    return lo + 3 * hi


def _longest(n: Int, mode: Int, label: StringSpan) raises:
    var inputs = List[List[Int]]()
    var plans = List[Tuple[Int, Int]]()
    for v in range(2):
        var data = _symbols(n, mode, v)
        var (lo, hi) = longest_palindromic_substring(data)
        var (a, b) = _longest_model(data, mode)
        assert_equal(lo, a)
        assert_equal(hi, b)
        _ = _longest_check(data, lo, hi)
        inputs.append(data^)
        plans.append((lo, hi))
    var turns = max(2, min(4096, 65536 // n))
    comptime for validate in [False, True]:
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for i in range(turns):
                ref data = inputs[i % 2]
                keep(data)
                comptime if validate:
                    var (a, b) = plans[i % 2]
                    check += _longest_check(data, a, b)
                else:
                    var (first, stop) = longest_palindromic_substring(
                        black_box(data[:])
                    )
                    check += first + 3 * stop
            report(
                label,
                n,
                "check" if validate else "plan",
                sample,
                turns,
                perf_counter_ns() - start,
                check,
            )


def _limits(n: Int, mode: Int, v: Int) -> List[Int]:
    var a = List[Int]()
    var state = UInt64(20261222 + 17 * v)
    for i in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        var item = 1 + Int(state >> 60)
        if mode == 1:
            item = 1
        elif mode == 2:
            item = n // 3 + v
        elif mode == 3:
            item = 0 if i == n // 2 + v else 1
        a.append(item)
    return a^


def _jump_distance(a: List[Int], mode: Int) -> Int:
    if mode == 2:
        return (len(a) - 2) // a[0] + 1
    # Backward dynamic program on the bounded-degree fixtures.
    var cost = List[Int](length=len(a), fill=len(a))
    cost[len(a) - 1] = 0
    for i in range(len(a) - 2, -1, -1):
        for j in range(i + 1, min(len(a), i + 1 + a[i])):
            cost[i] = min(cost[i], 1 + cost[j])
    return cost[0] if cost[0] < len(a) else -1


def _jump_check(data: List[Int], route: Optional[List[Int]]) raises -> Int:
    if not route:
        return -1
    ref path = route.value()
    assert_equal(path[0], 0)
    assert_equal(path[len(path) - 1], len(data) - 1)
    for i in range(1, len(path)):
        var prev = path[i - 1]
        assert_true(prev < path[i] and path[i] - prev <= data[prev])
    return len(path) - 1


def _jumps(n: Int, mode: Int, label: StringSpan) raises:
    var inputs = List[List[Int]]()
    var plans = List[Optional[List[Int]]]()
    for v in range(2):
        var data = _limits(n, mode, v)
        var route = minimum_jump_path(data)
        assert_equal(_jump_check(data, route), _jump_distance(data, mode))
        inputs.append(data^)
        plans.append(route^)
    var turns = max(2, min(4096, 65536 // n))
    comptime for validate in [False, True]:
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for i in range(turns):
                ref data = inputs[i % 2]
                keep(data)
                comptime if validate:
                    check += _jump_check(data, plans[i % 2])
                else:
                    var answer = minimum_jump_path(black_box(data[:]))
                    keep(answer)
                    check += len(answer.value()) - 1 if answer else -1
            report(
                label,
                n,
                "check" if validate else "plan",
                sample,
                turns,
                perf_counter_ns() - start,
                check,
            )


def main() raises:
    header()
    for n in [7, 32, 129, 513]:
        _fit(n, 1, "fit-one")
        _fit(n, 4, "fit-four")
        _fit(n, n - 2, "fit-many")
    for n in [7, 32, 129, 513]:
        _pal(n, 0, "pal-random")
        _pal(n, 1, "pal-flat")
        _pal(n, 2, "pal-alternating")
        _pal(n, 3, "pal-distinct")
    for n in [7, 32, 129, 1025, 65539]:
        _longest(n, 0, "longest-random")
        _longest(n, 1, "longest-flat")
        _longest(n, 2, "longest-alternating")
        _longest(n, 3, "longest-distinct")
    for n in [7, 32, 129, 1025, 65539]:
        _jumps(n, 0, "jump-random")
        _jumps(n, 1, "jump-ones")
        _jumps(n, 2, "jump-wide")
        _jumps(n, 3, "jump-blocked")
