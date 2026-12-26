"""Exhaustive threshold ties, sign classes, run counts and median models."""

from std.collections import ImmSpan
from std.math import erfc, inf, nan, sqrt
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import (
    RunsResult,
    StatisticsError,
    runs_test,
    median_runs_test,
    sample_median,
)


def _check(r: RunsResult, v: ImmSpan[Float64, _], t: Float64) raises:
    var pos = 0
    var neg = 0
    var runs = 0
    var last = 0
    for x in v:
        var sign = Int(x > t) - Int(x < t)
        if sign:
            pos += Int(sign == 1)
            neg += Int(sign == -1)
            runs += Int(sign != last)
            last = sign
    assert_equal(r.above, pos)
    assert_equal(r.below, neg)
    assert_equal(r.runs, runs)
    var n = Float64(pos + neg)
    var product = Float64(2 * pos * neg)
    var variance = product * (product - n) / (n * n * (n - 1))
    var z = Float64(0)
    if variance > 0:
        z = (Float64(runs) - 1 - product / n) / sqrt(variance)
    assert_true(abs(z - r.statistic) < 3e-12 * (1 + abs(z)))
    assert_true(abs(r.p_value - erfc(abs(z) / sqrt(Float64(2)))) < 3e-12)


def test_all_ternary_words_to_eight() raises:
    var count = 3
    for n in range(2, 9):
        count *= 3
        for word in range(count):
            var q = word
            var data = List[Float64](capacity=n)
            var seen = 0
            for _ in range(n):
                var x = q % 3 - 1
                seen += Int(x != 0)
                data.append(Float64(x))
                q //= 3
            if seen < 2:
                with assert_raises(error=StatisticsError.insufficient_samples):
                    _ = runs_test[8](data)
            else:
                comptime for w in [1, 2, 4, 8]:
                    _check(runs_test[w](data), data, 0)


def test_offsets_and_long_tie_bridges() raises:
    var s = UInt64(43)
    var x = List[Float64]()
    for i in range(513):
        s = s * 6364136223846793005 + 1442695040888963407
        x.append(Float64(Int(s % 5) - 2) if i % 51 < 7 else Float64(0))
    for n in [15, 16, 17, 31, 32, 33, 63, 64, 65, 123, 128, 129, 255, 509]:
        var v = ImmSpan(x)[1 : n + 1]
        for t in [Float64(-0.5), Float64(0), Float64(1), Float64(3)]:
            comptime for w in [1, 2, 4, 8]:
                _check(runs_test[w](v, t), v, t)
    var y: List[Float64] = [-0.0, 1, 0, -0.0, 0, -1, 0, -1, 1]
    _check(runs_test[4](y), y, 0)


def test_median_even_odd_and_ties_without_mutation() raises:
    var v: List[Float64] = [4, 4, 0, 9, 3, 2, 7, 5, 4]
    var old = v.copy()
    for n in [6, 7, 8, 9]:
        var sub = ImmSpan(v)[:n]
        _check(median_runs_test[4](sub), sub, sample_median(sub))
    assert_equal(v, old)
    var flat: List[Float64] = [1, 1, 1]
    var all = runs_test(flat)
    assert_equal(all.runs, 1)
    assert_equal(all.statistic, Float64(0))
    assert_equal(all.p_value, Float64(1))
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = median_runs_test(flat)


def test_balanced_known_table_and_large_counts() raises:
    var x: List[Float64] = [-1, -1, 1, 1, -1, -1, 1, 1]
    var a = runs_test(x)
    assert_equal(a.runs, 4)
    assert_true(abs(a.statistic + sqrt(Float64(7) / 12)) < 1e-14)
    var data = List[Float64](capacity=200003)
    for i in range(200003):
        data.append(Float64(1 - 2 * (i % 2)))
    _check(runs_test[8](data), data, 0)


def test_empty_singleton_and_nonfinite() raises:
    var v = List[Float64]()
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = runs_test(v)
    v.append(3)
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = median_runs_test(v)
    v.append(0)
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = runs_test(v)
    v.extend([1, 0, 1, 2, 1, 2])
    with assert_raises(error=StatisticsError.nonfinite_input):
        _ = runs_test(v, nan[.float64]())
    v[3] = inf[.float64]()
    with assert_raises(error=StatisticsError.nonfinite_input):
        _ = runs_test[8](v)
    with assert_raises(error=StatisticsError.nonfinite_input):
        _ = median_runs_test(v)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
