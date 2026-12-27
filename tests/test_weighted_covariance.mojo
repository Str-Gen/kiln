from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import nan, inf, sqrt
from datastructures import WeightedPairedStats, StatisticsError


def test_repeated_rows_and_large_offset() raises:
    var a = WeightedPairedStats()
    var xs = List[Float64]()
    var ys = List[Float64]()
    var sx = Float64(0)
    var sy = Float64(0)
    for k in range(503):
        var x = Float64((17 * k) % 103 - 57)
        var y = Float64((k * k + 19) % 73) - 0.25 * x
        var w = k % 5
        a.update(1e14 + x, -1e13 + y, Float64(w))
        for _ in range(w):
            xs.append(x)
            ys.append(y)
            sx += x
            sy += y
    var m = Float64(len(xs))
    var xy = Float64(0)
    var xx = Float64(0)
    var yy = Float64(0)
    for k in range(len(xs)):
        var dx = xs[k] - sx / m
        var dy = ys[k] - sy / m
        xy += dx * dy
        xx += dx * dx
        yy += dy * dy
    assert_true(abs(a.population_covariance() - xy / m) < 1e-10)
    assert_true(abs(a.correlation() - xy / sqrt(xx * yy)) < 1e-13)
    assert_equal(a.x_stats().mean(), 1e14 + sx / m)
    assert_equal(a.y_stats().mean(), -1e13 + sy / m)
    assert_equal(a.total_weight(), m)


def test_merge_both_orders_and_copy() raises:
    var a = WeightedPairedStats()
    var b = WeightedPairedStats()
    var all_rows = WeightedPairedStats()
    for i in range(-23, 50):
        var x = Float64(i)
        var y = 7 - 3 * x
        var w = Float64(i % 7 + 1) / 4
        all_rows.update(x, y, w)
        if i < 0:
            a.update(x, y, w)
        else:
            b.update(x, y, w)
    var r = b.copy()
    r.merge(a)
    a.merge(b)
    b.reset()
    a.merge(b)
    b.merge(a)
    for s in [a.copy(), b.copy(), r.copy()]:
        assert_equal(s.count(), all_rows.count())
        assert_true(
            abs(s.population_covariance() - all_rows.population_covariance())
            < 1e-10
        )
        assert_true(abs(s.correlation() + 1) < 1e-14)
        var x = s.x_stats()
        x.reset()
        assert_equal(s.count(), 73)


def test_failures_are_transactional() raises:
    var a = WeightedPairedStats()
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = a.population_covariance()
    a.update(2, 1, 1)
    assert_equal(a.population_covariance(), 0.0)
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = a.correlation()
    a.update(2, -3, 1)
    with assert_raises(error=StatisticsError.constant_sample):
        _ = a.correlation()
    with assert_raises(error=StatisticsError.nonfinite_input):
        a.update(2, nan[DType.float64](), 0)
    with assert_raises(error=StatisticsError.invalid_weight):
        a.update(2, 3, -1)
    with assert_raises(error=StatisticsError.arithmetic_overflow):
        a.update(2, 1e308, 1)
    assert_equal(a.count(), 2)
    assert_equal(a.y_stats().mean(), -1.0)


def test_transactional_batches_and_widths() raises:
    var xs = List[Float64]()
    var ys = List[Float64]()
    var ws = List[Float64]()
    var direct = WeightedPairedStats()
    direct.update(1e14, 2e14, 3)
    for k in range(71):
        comptime for w in [1, 2, 4, 8]:
            var a = WeightedPairedStats()
            a.update(1e14, 2e14, 3)
            a.update_all[w](xs, ys, ws)
            assert_equal(a.count(), direct.count())
            assert_true(
                abs(a.population_covariance() - direct.population_covariance())
                < 1e-10
            )
            if a.count() > 2:
                assert_true(abs(a.correlation() - direct.correlation()) < 1e-13)
        xs.append(1e14 + Float64(k % 17))
        ys.append(2e14 - Float64(k % 13))
        ws.append(Float64(k % 5) / 2)
        direct.update(xs[k], ys[k], ws[k])
    with assert_raises(error=StatisticsError.length_mismatch):
        direct.update_all[8](xs, List[Float64](), ws)
    var old = direct.population_covariance()
    ys[55] = nan[DType.float64]()
    with assert_raises(error=StatisticsError.nonfinite_input):
        direct.update_all[4](xs, ys, ws)
    assert_equal(direct.population_covariance(), old)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
