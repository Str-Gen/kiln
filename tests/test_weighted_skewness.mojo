from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import sqrt, inf
from datastructures import WeightedShape, StatisticsError


def test_bernoulli_and_reflection() raises:
    for k in range(1, 16):
        var p = Float64(k) / 16
        var a = WeightedShape()
        var b = WeightedShape()
        a.update(0, 1 - p)
        a.update(1, p)
        b.update(1e14, 1 - p)
        b.update(1e14 - 1, p)
        var expected = (1 - 2 * p) / sqrt(p * (1 - p))
        assert_true(abs(a.skewness() - expected) < 1e-14)
        assert_true(abs(b.skewness() + expected) < 1e-14)
        assert_equal(a.central_moment[2](), p * (1 - p))
        assert_equal(a.central_moment[3](), p * (1 - p) * (1 - 2 * p))
        assert_equal(a.total_weight(), 1.0)


def test_every_split_and_translated_data() raises:
    var all_rows = WeightedShape()
    for i in range(60):
        all_rows.update(Float64(i * i), Float64(i % 9))
    for k in range(61):
        var a = WeightedShape()
        var b = WeightedShape()
        for i in range(60):
            var x = 1e14 + Float64(i * i)
            if i < k:
                a.update(x, Float64(i % 9))
            else:
                b.update(x, Float64(i % 9))
        a.merge(b)
        assert_equal(a.count(), all_rows.count())
        assert_true(abs(a.skewness() - all_rows.skewness()) < 1e-13)
        assert_true(
            abs(a.excess_kurtosis() - all_rows.excess_kurtosis()) < 1e-13
        )
        assert_equal(a.stats().mean(), 1e14 + all_rows.stats().mean())


def test_initial_and_constant_cases() raises:
    var q = WeightedShape()
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = q.skewness()
    q.update(17, 0)
    assert_equal(q.count(), 0)
    q.update(5, 0.5)
    q.update(5, 3)
    with assert_raises(error=StatisticsError.constant_sample):
        _ = q.skewness()
    with assert_raises(error=StatisticsError.constant_sample):
        _ = q.excess_kurtosis()
    with assert_raises(error=StatisticsError.nonfinite_input):
        q.update(inf[DType.float64](), 0)
    with assert_raises(error=StatisticsError.invalid_weight):
        q.update(8, -1)
    assert_equal(q.count(), 2)
    assert_equal(q.central_moment[4](), 0.0)
    q.reset()
    assert_equal(q.total_weight(), 0.0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
