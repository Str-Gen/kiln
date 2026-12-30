"""Exact partial boundary weights and independent expanded observations."""

from std.math import nan, nextafter
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    WeightedTailStats,
    TailStats,
    StatisticsError as Failure,
)


def test_repeated_values_and_stable_associated_rows() raises:
    for high in [False, True]:
        var a = WeightedTailStats[2](25, upper=high)
        var expanded = TailStats(200, upper=high)
        var keys = List[Int]()
        var columns = List[Int]()
        var order = List[Int]()
        for i in range(25):
            var x = (3 * i + 11) % 9 + 1
            var w = (7 * i + 3) % 8 + 1
            a.update(
                Float64(x),
                Float64(w),
                variates=[Float64(i - 12), Float64(2 * x)],
            )
            for _ in range(w):
                expanded.update(Float64(x))
                order.append(len(keys))
                keys.append(x)
                columns.append(i - 12)

        def first(u: Int, v: Int) {imm keys, high} -> Bool:
            return keys[u] > keys[v] if high else keys[u] < keys[v]

        sort[stable=True](order, first)
        var q = a.snapshot()
        var t = expanded.snapshot()
        for j in range(1, 256):
            var p = Float64(j) / 256
            var mass = len(keys) * (256 - j if high else j)
            var remaining = mass
            var sum = 0
            var dot = 0
            for index in order:
                var take = min(256, remaining)
                sum += take * keys[index]
                dot += take * columns[index]
                remaining -= take
                if not remaining:
                    break
            var got = q.coherent_mean(p)
            assert_equal(got, Float64(sum) / Float64(mass))
            assert_equal(got, t.mean(p))
            var v = q.coherent_variate_means(p)
            var rel = q.coherent_variate_means(p, relative=True)
            assert_equal(v[0], Float64(dot) / Float64(mass))
            assert_equal(v[1], 2 * got)
            assert_equal(rel[0], Float64(dot) / Float64(sum))
            assert_equal(rel[1], 2.0)


def test_whole_and_fractional_boundaries() raises:
    var a = WeightedTailStats[1](2, upper=True)
    a.update(200, 1, variates=[80])
    a.update(10, 4, variates=[2])
    a.update(80, 3, variates=[60])
    var q = a.snapshot()
    assert_equal(q.whole_mean(0.75), 110.0)
    assert_equal(q.coherent_mean(0.75), 140.0)
    assert_equal(q.coherent_variate_means(0.75)[0], 70.0)
    assert_equal(q.coherent_variate_means(0.75, relative=True)[0], 0.5)
    for p in [Float64(0.5), 0.875]:
        assert_equal(q.coherent_mean(p), q.whole_mean(p))
        assert_equal(q.coherent_variate_means(p), q.variate_means(p))
    with assert_raises(error=Failure.insufficient_samples):
        _ = q.coherent_mean(nextafter(Float64(0.5), 0))
    with assert_raises(error=Failure.insufficient_samples):
        _ = q.coherent_variate_means(0.25)


def test_exact_complement_overflow_and_cancellation() raises:
    var p = bitcast[.float64](UInt64(1))
    var x = Float64.max_finite
    var upper = WeightedTailStats[1](2, upper=True)
    upper.update(-x, x, variates=[x])
    upper.update(x, x, variates=[-x])
    var a = upper.snapshot()
    assert_equal(a.coherent_mean(p), p * x)
    assert_equal(a.coherent_mean(0.25), x / 3)
    assert_equal(a.coherent_variate_means(p)[0], -p * x)
    assert_equal(a.coherent_variate_means(p, relative=True)[0], -1.0)
    var lower = WeightedTailStats(2)
    lower.update(-x, x)
    lower.update(x, x)
    assert_equal(lower.snapshot().coherent_mean(0.75), -x / 3)


def test_target_below_one_subnormal() raises:
    var tiny = bitcast[.float64](UInt64(1))
    var a = WeightedTailStats[1](2)
    a.update(1, tiny, variates=[-2])
    a.update(2, tiny, variates=[3])
    var q = a.snapshot()
    assert_equal(q.coherent_mean(tiny), 1.0)
    assert_equal(q.coherent_variate_means(tiny)[0], -2.0)
    assert_equal(q.coherent_mean(0.75), Float64(4) / 3)
    assert_equal(q.coherent_variate_means(0.75)[0], -Float64(1) / 3)
    assert_equal(q.coherent_variate_means(0.75, relative=True)[0], -0.25)


def test_exact_zero_and_unrepresentable_shares() raises:
    var a = WeightedTailStats[1](2)
    a.update(-1, 1, variates=[4])
    a.update(1, 3, variates=[2])
    var q = a.snapshot()
    assert_equal(bitcast[.uint64](q.coherent_mean(0.5)), UInt64(0))
    with assert_raises(error=Failure.zero_tail_mean):
        _ = q.coherent_variate_means(0.5, relative=True)
    assert_equal(q.coherent_variate_means(0.5)[0], 3.0)
    assert_equal(q.variate_means(0.5, relative=True)[0], 5.0)
    a.reset()
    a.update(-bitcast[.float64](UInt64(1)), variates=[-1])
    with assert_raises(error=Failure.arithmetic_overflow):
        _ = a.snapshot().coherent_variate_means(0.5, relative=True)


def test_empty_and_probability_errors() raises:
    var q = WeightedTailStats[1](1).snapshot()
    with assert_raises(error=Failure.insufficient_samples):
        _ = q.coherent_mean(0.5)
    with assert_raises(error=Failure.insufficient_samples):
        _ = q.coherent_variate_means(0.5)
    for p in [Float64(0), 1, nan[.float64]()]:
        with assert_raises(error=Failure.invalid_probability):
            _ = q.coherent_mean(p)
        with assert_raises(error=Failure.invalid_probability):
            _ = q.coherent_variate_means(p, relative=True)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
