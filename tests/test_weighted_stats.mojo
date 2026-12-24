"""Weighted centered sums against explicit repetitions and two independent passes."""

from std.math import nan, inf
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import RunningStats, WeightedStats, StatisticsError


def _check(s: WeightedStats, x: List[Float64], w: List[Float64]) raises:
    var n = 0
    var m = Float64(0)
    var a = Float64(0)
    var u = Float64(0)
    for i in range(len(x)):
        if w[i] > 0:
            if not n:
                a = x[i]
            n += 1
            u += w[i] * (x[i] - a)
            m += w[i]
    assert_equal(s.count(), n)
    assert_true(abs(s.total_weight() - m) <= 1e-14 * m)
    if n == 0:
        with assert_raises(error=StatisticsError.insufficient_samples):
            _ = s.mean()
        with assert_raises(error=StatisticsError.insufficient_samples):
            _ = s.population_variance()
        return
    u /= m
    var sq = Float64(0)
    for i in range(len(x)):
        if w[i] > 0:
            var delta = (x[i] - a) - u
            sq += w[i] * (delta * delta)
    assert_true(abs(s.mean() - (a + u)) <= 1e-14 * abs(a) + 1e-13)
    assert_true(abs(s.population_variance() - sq / m) <= 3e-13 * (sq / m))


def test_identity_and_reset() raises:
    var s = WeightedStats()
    s.update(5, -0.0)
    _check(s, [], [])
    s.update(42, 0.125)
    var saved = s.copy()
    s.reset()
    _check(s, [], [])
    s.merge(saved)
    _check(s, [42], [0.125])
    s.update(-1e308, 0)
    _check(saved, [42], [0.125])
    _check(s, [42], [0.125])


def test_frequency_equivalence() raises:
    var s = WeightedStats()
    var expanded = RunningStats()
    for i in range(500):
        var x = 1e12 + Float64((i * 17) % 59) / 8
        var w = (31 * i + 2) % 9
        s.update(x, Float64(w))
        for _ in range(w):
            expanded.update(x)
        assert_equal(s.total_weight(), Float64(expanded.count()))
        assert_true(abs(s.mean() - expanded.mean()) <= 0.000123)
        assert_true(
            abs(s.population_variance() - expanded.population_variance())
            < 4e-13
        )


def test_all_splits_and_masks() raises:
    var x = List[Float64]()
    var w = List[Float64]()
    var s = WeightedStats()
    for i in range(41):
        x.append(Float64((i * i * 13) % 31) - 7 if i % 4 else 1e308)
        w.append(Float64((i * 3) % 17) / 8 if i % 4 else 0)
        s.update(x[i], w[i])
        _check(s, x, w)
        comptime for width in [1, 2, 4, 8]:
            for split in range(len(x) + 1):
                var a = WeightedStats()
                var b = WeightedStats()
                a.update_all[width](Span(x)[:split], Span(w)[:split])
                b.update_all[width](Span(x)[split:], Span(w)[split:])
                a.merge(b)
                _check(a, x, w)
    var bulk = WeightedStats()
    bulk.update_all(x, w)
    assert_equal(s.mean(), bulk.mean())
    assert_equal(s.population_variance(), bulk.population_variance())


def test_weight_rescaling_and_extreme_ratios() raises:
    var x: List[Float64] = [-12, 4, 0, 1, 3, 2, 8, 99]
    for scale in [Float64(1e-200), Float64(1), Float64(1e200)]:
        var w: List[Float64] = [
            scale,
            3 * scale,
            2 * scale,
            7 * scale,
            5 * scale,
            17 * scale,
            scale,
            0,
        ]
        var s = WeightedStats()
        s.update_all[4](x, w)
        _check(s, x, w)
    # The small share underflows, yet both the shift and M2 are representable.
    for reverse in range(2):
        var a = WeightedStats()
        if reverse:
            a.update(1e300, 1e-300)
            a.update(0, 1e300)
        else:
            a.update(0, 1e300)
            a.update(1e300, 1e-300)
        assert_true(abs(a.mean() / 1e-300 - 1) < 1e-14)
        assert_true(abs(a.population_variance() - 1) < 1e-14)


def test_invalid_and_overflow_are_transactional() raises:
    var s = WeightedStats()
    s.update(5, 2)
    var x = List[Float64](length=17, fill=2)
    var w = x.copy()
    with assert_raises(error=StatisticsError.length_mismatch):
        s.update_all[4](x, Span(w)[1:])
    with assert_raises(error=StatisticsError.nonfinite_input):
        s.update(nan[.float64](), 0)
    with assert_raises(error=StatisticsError.nonfinite_input):
        s.update(0, inf[.float64]())
    with assert_raises(error=StatisticsError.invalid_weight):
        s.update(10, -1)
    for i in range(len(w)):
        w[i] = -1
        with assert_raises(error=StatisticsError.invalid_weight):
            s.update_all[4](x, w)
        w[i] = nan[.float64]()
        with assert_raises(error=StatisticsError.nonfinite_input):
            s.update_all[4](x, w)
        w[i] = 2
        x[i] = 1e200
        with assert_raises(error=StatisticsError.arithmetic_overflow):
            s.update_all[8](x, w)
        x[i] = 2
        _check(s, [5], [2])
    s.reset()
    s.update(1, 1e308)
    var other = s.copy()
    with assert_raises(error=StatisticsError.arithmetic_overflow):
        s.merge(other)
    _check(s, [1], [1e308])


def test_zero_weights_at_exact_count_limit() raises:
    var s = WeightedStats()
    s.update(1, 1)
    for _ in range(53):
        var other = s.copy()
        s.merge(other)
    var zeros = List[Float64](length=8, fill=0)
    s.update_all[4](zeros, zeros)
    assert_equal(s.count(), 1 << 53)
    with assert_raises(error=StatisticsError.count_overflow):
        s.update(2, 1)
    zeros[7] = 1
    with assert_raises(error=StatisticsError.count_overflow):
        s.update_all[4](zeros, zeros)
    assert_equal(s.mean(), 1)


def test_continuation_empty_lanes_and_quotient_range() raises:
    var x: List[Float64] = [1, 2, 4, 1e308, 8, 1, 6, -1e308, 3, 7, -4]
    var w: List[Float64] = [1, 2, 8, 0, 1, 8, 1, 0, 2, 2, 4]
    comptime for width in [1, 2, 4, 8]:
        var s = WeightedStats()
        s.update(x[0], w[0])
        s.update_all[width](Span(x)[1:], Span(w)[1:])
        s.update_all[width](Span(x)[:0], Span(w)[:0])
        _check(s, x, w)
    var huge = WeightedStats()
    huge.update(0, 1e-200)
    huge.update(1e200, 1e-200)
    assert_equal(huge.mean(), 5e199)
    with assert_raises(error=StatisticsError.arithmetic_overflow):
        _ = huge.population_variance()
    huge._mass = -1
    with assert_raises(error=StatisticsError.invalid_state):
        _ = huge.mean()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
