"""Paired column retention, whole-row means and exact share arithmetic."""

from std.math import inf, nan
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    WeightedTailStats,
    WeightedTailSummary,
    StatisticsError as Failure,
)


def _model[d: Int]() raises where d > 0:
    for high in [False, True]:
        var a = WeightedTailStats[d](18, upper=high)
        var keys = List[Int]()
        var weights = List[Int]()
        var order = List[Int]()
        var total = 0
        for i in range(75):
            var x = (i * i + 17 * i + 2) % 13 + 1
            var w = (9 * i + 3) % 17
            var extras = Array[Float64, d](fill=0)
            for j in range(d):
                extras[j] = Float64((len(keys) + 1) * (j + 1) - 37)
            a.update(Float64(x), Float64(w) / 16, variates=extras)
            for j in range(d):
                extras[j] = nan[.float64]()
            if w:
                order.append(len(keys))
                keys.append(x)
                weights.append(w)
                total += w
            if i % 7:
                continue

            def first(u: Int, v: Int) {imm keys, high} -> Bool:
                return keys[u] > keys[v] if high else keys[u] < keys[v]

            sort[stable=True](order, first)
            var q: WeightedTailSummary[d] = a.snapshot()
            for k in range(1, 32):
                var p = Float64(k) / 32
                var target = total * (32 - k if high else k)
                var n = 0
                var sum = 0
                var score = 0
                var ix = 0
                while sum * 32 < target:
                    var z = order[n]
                    sum += weights[z]
                    score += keys[z] * weights[z]
                    ix += (z + 1) * weights[z]
                    n += 1
                if n > len(q):
                    with assert_raises(error=Failure.insufficient_samples):
                        _ = q.variate_means(p)
                else:
                    var absolute = q.variate_means(p)
                    var ratios = q.variate_means(p, relative=True)
                    assert_equal(q.cut(p).index, order[n - 1])
                    assert_equal(q.whole_mean(p), Float64(score) / Float64(sum))
                    for j in range(d):
                        var dot = Float64(ix * (j + 1) - 37 * sum)
                        assert_equal(absolute[j], dot / Float64(sum))
                        assert_equal(ratios[j], dot / Float64(score))


def test_permutations_and_selected_column_counts() raises:
    comptime for i in range(4):
        comptime d = (1, 2, 3, 7)[i]
        comptime if d > 0:
            _model[d]()


def test_signed_relative_ratios_and_cancellation() raises:
    var a = WeightedTailStats[2](3)
    var x = Float64.max_finite
    a.update(-x, x, variates=[x, -x])
    a.update(x, x, variates=[-x, x])
    a.update(-3, x, variates=[6, -1])
    var q = a.snapshot()
    var avg = q.variate_means(0.75)
    var share = q.variate_means(0.75, relative=True)
    assert_equal(avg[0], 2.0)
    assert_equal(avg[1], -Float64(1) / 3)
    assert_equal(share[0], -2.0)
    assert_equal(share[1], Float64(1) / 3)


def test_ratio_uses_unrounded_totals() raises:
    var tiny = bitcast[.float64](UInt64(1))
    var a = WeightedTailStats[1](2)
    a.update(0, 3, variates=[0])
    a.update(tiny, 1, variates=[2 * tiny])
    var q = a.snapshot()
    assert_equal(q.whole_mean(0.875), 0.0)
    assert_equal(q.variate_means(0.875)[0], 0.0)
    assert_equal(q.variate_means(0.875, relative=True)[0], 2.0)
    a.reset()
    a.update(-tiny, variates=[0])
    assert_equal(
        bitcast[.uint64](a.snapshot().variate_means(0.5, relative=True)[0]),
        UInt64(0),
    )


def test_singular_and_overflowing_ratios() raises:
    var a = WeightedTailStats[2](2)
    a.update(4, variates=[1, 2])
    a.update(-4, variates=[7, 0])
    var q = a.snapshot()
    with assert_raises(error=Failure.zero_tail_mean):
        _ = q.variate_means(0.75, relative=True)
    assert_equal(q.variate_means(0.75)[0], 4.0)
    a.reset()
    a.update(bitcast[.float64](UInt64(1)), variates=[0, Float64.max_finite])
    with assert_raises(error=Failure.arithmetic_overflow):
        _ = a.snapshot().variate_means(0.5, relative=True)
    assert_equal(a.snapshot().variate_means(0.5)[1], Float64.max_finite)


def test_failed_updates_and_immutable_results() raises:
    var a = WeightedTailStats[2](2)
    with assert_raises(error=Failure.insufficient_samples):
        _ = a.snapshot().variate_means(0.5)
    a.update(2, 2, variates=[1, 3])
    for bad in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        for w in [Float64(0), 1]:
            with assert_raises(error=Failure.nonfinite_input):
                a.update(3, w, variates=[4, bad])
    with assert_raises(error=Failure.invalid_weight):
        a.update(1, -1, variates=[0, 0])
    var b = a.copy()
    var q = a.snapshot()
    var spare = q.copy()
    b.update(1, 4, variates=[-7, 4])
    a.reset()
    assert_equal(b.snapshot().variate_means(0.5)[0], -7.0)
    assert_equal(q.count(), 1)
    assert_equal(q.total_weight(), 2.0)
    var result = q.variate_means(0.5)
    result[0] = 42
    assert_equal(result[0], 42.0)
    assert_equal(q.variate_means(0.5)[0], 1.0)
    assert_equal(spare.variate_means(0.5)[1], 3.0)
    with assert_raises(error=Failure.invalid_probability):
        _ = q.variate_means(0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
