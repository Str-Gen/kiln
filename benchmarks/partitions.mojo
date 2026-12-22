"""Timing partition recovery and separate witness validation."""

from std.testing import assert_equal, assert_true
from std.benchmark import keep, black_box
from std.math import inf
from std.time import perf_counter_ns
from datastructures import (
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


def main() raises:
    header()
    for n in [7, 32, 129, 513]:
        _fit(n, 1, "fit-one")
        _fit(n, 4, "fit-four")
        _fit(n, n - 2, "fit-many")
