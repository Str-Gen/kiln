"""Centered two-pass covariance and scalar/SIMD ingestion over all splits."""

from std.math import inf, nan, sqrt
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import PairedStats, StatisticsError


def _check(s: PairedStats, x: List[Float64], y: List[Float64]) raises:
    var n = len(x)
    assert_equal(s.count(), n)
    assert_equal(s.x_stats().count(), n)
    assert_equal(s.y_stats().count(), n)
    if n == 0:
        with assert_raises(error=StatisticsError.insufficient_samples):
            _ = s.population_covariance()
        return
    var u = Float64(0)
    var v = Float64(0)
    for i in range(n):
        u += x[i] - x[0]
        v += y[i] - y[0]
    u /= Float64(n)
    v /= Float64(n)
    var xx = Float64(0)
    var yy = Float64(0)
    var xy = Float64(0)
    for i in range(n):
        var a = x[i] - x[0] - u
        var b = y[i] - y[0] - v
        xx += a * a
        yy += b * b
        xy += a * b
    var norm = sqrt(xx) * sqrt(yy)
    var eps = 2e-13
    assert_true(
        abs(s.x_stats().mean() - (x[0] + u)) <= eps * (abs(x[0]) + sqrt(xx))
    )
    assert_true(
        abs(s.y_stats().mean() - (y[0] + v)) <= eps * (abs(y[0]) + sqrt(yy))
    )
    assert_true(
        abs(s.x_stats().population_variance() * Float64(n) - xx) <= eps * xx
    )
    assert_true(
        abs(s.y_stats().population_variance() * Float64(n) - yy) <= eps * yy
    )
    assert_true(abs(s.population_covariance() * Float64(n) - xy) <= eps * norm)
    if n > 1:
        assert_true(
            abs(s.sample_covariance() * Float64(n - 1) - xy) <= eps * norm
        )
        if norm > 0:
            assert_true(abs(s.correlation() - xy / norm) <= eps)
            assert_true(abs(s.correlation()) <= 1)
        else:
            with assert_raises(error=StatisticsError.constant_sample):
                _ = s.correlation()
    else:
        with assert_raises(error=StatisticsError.insufficient_samples):
            _ = s.sample_covariance()
        with assert_raises(error=StatisticsError.insufficient_samples):
            _ = s.correlation()


def test_start_reset_and_independence() raises:
    var stats = PairedStats()
    _check(stats, [], [])
    stats.update(5, 4)
    _check(stats, [5], [4])
    var saved = stats.copy()
    stats.update(5, -1)
    _check(stats, [5, 5], [4, -1])
    var x = stats.x_stats()
    x.reset()
    assert_equal(stats.x_stats().count(), 2)
    stats.reset()
    _check(stats, [], [])
    stats.merge(saved)
    _check(stats, [5], [4])
    _check(saved, [5], [4])


def test_shifted_unaligned_splits() raises:
    var x = List[Float64]()
    var y = List[Float64]()
    var ordered = PairedStats()
    for i in range(38):
        x.append(1e14 + Float64((i * 43) % 29) / 8)
        y.append(-1e13 + Float64((i * i * 19) % 37) / 16)
        ordered.update(x[i], y[i])
        _check(ordered, x, y)
        comptime for w in [1, 2, 4, 8]:
            for split in range(len(x) + 1):
                var a = PairedStats()
                var b = PairedStats()
                a.update_all[w](Span(x)[:split], Span(y)[:split])
                b.update_all[w](Span(x)[split:], Span(y)[split:])
                a.merge(b)
                _check(a, x, y)
                assert_equal(b.count(), len(x) - split)
    var bulk = PairedStats()
    bulk.update_all(x, y)
    assert_equal(ordered.correlation(), bulk.correlation())
    assert_equal(ordered.sample_covariance(), bulk.sample_covariance())


def test_large_and_small_scales() raises:
    for scale in [Float64(1e-140), Float64(1), Float64(1e140)]:
        var x = List[Float64]()
        var y = List[Float64]()
        for i in range(103):
            x.append(Float64(i - 8) * scale)
            y.append(-Float64(i - 8) * (2 * scale))
        var s = PairedStats()
        s.update_all[8](x, y)
        _check(s, x, y)
        assert_true(abs(s.correlation() + 1) < 1e-14)
        for i in range(len(y)):
            y[i] = Float64((17 * i) % 19) / scale
        s.reset()
        s.update_all[4](x, y)
        _check(s, x, y)


def test_failure_rolls_back() raises:
    var x = List[Float64](length=17, fill=2)
    var y = x.copy()
    var s = PairedStats()
    s.update(5, -3)
    with assert_raises(error=StatisticsError.length_mismatch):
        s.update_all(x, Span(y)[1:])
    for i in range(len(x)):
        y[i] = nan[.float64]()
        with assert_raises(error=StatisticsError.nonfinite_input):
            s.update_all[4](x, y)
        y[i] = 2
        x[i] = 1e200
        with assert_raises(error=StatisticsError.arithmetic_overflow):
            s.update_all[8](x, y)
        x[i] = 2
        _check(s, [5], [-3])
    with assert_raises(error=StatisticsError.nonfinite_input):
        s.update(inf[.float64](), 1)
    var far = PairedStats()
    far.update(1, 1e300)
    with assert_raises(error=StatisticsError.arithmetic_overflow):
        s.merge(far)
    _check(s, [5], [-3])


def test_count_boundary_and_damaged_state() raises:
    var s = PairedStats()
    s.update(1, 2)
    for _ in range(53):
        var other = s.copy()
        s.merge(other)
    assert_equal(s.count(), 1 << 53)
    with assert_raises(error=StatisticsError.count_overflow):
        s.update(1, 2)
    s._y.reset()
    with assert_raises(error=StatisticsError.invalid_state):
        _ = s.sample_covariance()


def test_continue_bulk_and_failed_count_merge() raises:
    var x: List[Float64] = [3, 1, 7, 9, 15, 0, -12, 4, 0, 9, 2, 1, -1]
    var y: List[Float64] = [8, 9, 0, 1, 2, -4, -1, 7, 8, 7, 6, 2, 3]
    comptime for width in [1, 2, 4, 8]:
        var s = PairedStats()
        s.update(x[0], y[0])
        s.update_all[width](Span(x)[1:], Span(y)[1:])
        s.update_all[width](Span(x)[:0], Span(y)[:0])
        _check(s, x, y)
    var full = PairedStats()
    full.update(1, 2)
    for _ in range(53):
        var other = full.copy()
        full.merge(other)
    var spare = PairedStats()
    spare.update(3, 5)
    with assert_raises(error=StatisticsError.count_overflow):
        spare.merge(full)
    _check(spare, [3], [5])
    assert_equal(full.count(), 1 << 53)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
