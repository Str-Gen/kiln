from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import nan
from datastructures import PSquareCDF, StatisticsError


def test_startup_and_regular_grid() raises:
    var a = PSquareCDF(4)
    assert_equal(len(a), 5)
    for i in [3, 0, 1, 4]:
        a.update(Float64(i))
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = a.point(0)
    a.update(2)
    for i in range(5):
        var x, p = a.point(i)
        assert_equal(x, Float64(i))
        assert_equal(p, Float64(i + 1) / 5)
    for i in range(5, 1001):
        a.update(Float64(i))
    for i in range(5):
        var x, p = a.point(i)
        assert_true(abs(x - Float64(250 * i)) <= 1)
        assert_true(abs(p - (x + 1) / 1001) < 1e-14)
    var b = a.copy()
    b.reset()
    assert_equal(b.count(), 0)
    assert_equal(a.count(), 1001)


def test_endpoints_and_equal_samples() raises:
    var q = PSquareCDF[2](1)
    for i in range(1, 201):
        q.update(SIMD[DType.float64, 2](7, Float64(200 - i)))
    var lower, p = q.point(0)
    var upper, r = q.point(1)
    assert_equal(lower[0], 7.0)
    assert_equal(upper[0], 7.0)
    assert_equal(lower[1], 0.0)
    assert_equal(upper[1], 199.0)
    assert_equal(p[0], 1.0 / 200)
    assert_equal(r[1], 1.0)


def test_errors_and_ordered_ordinates() raises:
    for size in [-1, 0, Int.max]:
        with assert_raises(error=StatisticsError.invalid_window):
            _ = PSquareCDF(size)
    var q = PSquareCDF(17)
    for k in range(1007):
        q.update(Float64((k * 113) % 101))
    with assert_raises(error=StatisticsError.nonfinite_input):
        q.update(nan[.float64]())
    assert_equal(q.count(), 1007)
    for i in [-1, 18]:
        with assert_raises(error=StatisticsError.invalid_probability):
            _ = q.point(i)
    for i in range(1, len(q)):
        var x, p = q.point(i - 1)
        var y, r = q.point(i)
        assert_true(x <= y and p < r)
    var hi, one = q.point(len(q) - 1)
    assert_equal(hi, 100.0)
    assert_equal(one, 1.0)


def test_lanes_match_scalar_cumulative_positions() raises:
    comptime for w in [2, 4, 8]:
        var a = PSquareCDF[w](7)
        var scalar = List[PSquareCDF[1]]()
        for _ in range(w):
            scalar.append(PSquareCDF(7))
        for k in range(263):
            var x = SIMD[DType.float64, w](0)
            for j in range(w):
                x[j] = Float64((k * (j + 3)) % 5)
                scalar[j].update(x[j])
            a.update(x)
            if a.ready():
                for i in range(len(a)):
                    var h, p = a.point(i)
                    for j in range(w):
                        var y, z = scalar[j].point(i)
                        assert_equal(h[j], y)
                        assert_equal(p[j], z)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
