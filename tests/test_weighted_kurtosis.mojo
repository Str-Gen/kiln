from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import sqrt
from datastructures import WeightedShape, StatisticsError


def test_symmetric_atoms() raises:
    for i in range(1, 50):
        var q = WeightedShape()
        var w = Float64(i)
        q.update(-4, w)
        q.update(4, w)
        q.update(0, 10)
        var p = 2 * w / (2 * w + 10)
        assert_true(abs(q.central_moment[4]() - 256 * p) < 1e-12)
        assert_true(abs(q.excess_kurtosis() - (1 / p - 3)) < 1e-13)
        assert_equal(q.skewness(), 0.0)


def test_centered_two_pass_and_scale() raises:
    var a = WeightedShape()
    var b = WeightedShape()
    var mass = Float64(0)
    var first = Float64(0)
    for k in range(509):
        var x = Float64((k * k + 37 * k) % 113) - 54
        var w = Float64((k * 17) % 19)
        a.update(x, w)
        b.update(x * 1e45, w * 0.25)
        first += w * x
        mass += w
    var second = Float64(0)
    var fourth = Float64(0)
    for k in range(509):
        var d = Float64((k * k + 37 * k) % 113) - 54 - first / mass
        var w = Float64((k * 17) % 19)
        second += w * d * d
        fourth += w * d * d * d * d
    var expected = fourth / second * (mass / second) - 3
    assert_true(abs(a.excess_kurtosis() - expected) < 1e-13)
    assert_true(abs(b.excess_kurtosis() - expected) < 1e-13)


def test_overflow_preserves_state() raises:
    var a = WeightedShape()
    a.update(1, 1)
    a.update(-1, 1)
    var b = WeightedShape()
    b.update(1e100, 1)
    with assert_raises(error=StatisticsError.arithmetic_overflow):
        a.merge(b)
    with assert_raises(error=StatisticsError.arithmetic_overflow):
        a.update(1e100, 1)
    assert_equal(a.count(), 2)
    assert_equal(a.excess_kurtosis(), -2.0)
    assert_equal(a.stats().mean(), 0.0)


def test_widths_empty_lanes_and_rollback() raises:
    var xs = List[Float64]()
    var ws = List[Float64]()
    var direct = WeightedShape()
    for k in range(67):
        comptime for w in [1, 2, 4, 8]:
            var a = WeightedShape()
            a.update_all[w](xs, ws)
            assert_equal(a.count(), direct.count())
            if direct.count() > 1:
                assert_true(abs(a.skewness() - direct.skewness()) < 1e-12)
                assert_true(
                    abs(a.excess_kurtosis() - direct.excess_kurtosis()) < 1e-12
                )
        xs.append(1e14 + Float64(k % 31) if k % 4 else 1e308)
        ws.append(Float64(k % 4) / 2)
        direct.update(xs[k], ws[k])
    var saved = direct.excess_kurtosis()
    with assert_raises(error=StatisticsError.length_mismatch):
        direct.update_all[8](xs, List[Float64]())
    ws[65] = -2
    with assert_raises(error=StatisticsError.invalid_weight):
        direct.update_all[8](xs, ws)
    assert_equal(direct.excess_kurtosis(), saved)
    var huge: List[Float64] = [0, 1e100]
    var unit: List[Float64] = [1, 1]
    with assert_raises(error=StatisticsError.arithmetic_overflow):
        direct.update_all[2](huge, unit)
    assert_equal(direct.excess_kurtosis(), saved)


def test_unrepresentable_fourth_moment() raises:
    var q = WeightedShape()
    q.update(-1e-100, 1)
    with assert_raises(error=StatisticsError.arithmetic_overflow):
        q.update(1e-100, 1)
    assert_equal(q.count(), 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
