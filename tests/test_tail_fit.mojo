"""Exact method-of-moments ratios on both sides of a threshold."""

from std.math import inf, nan, ldexp
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import ThresholdTail, ParetoTail, StatisticsError as Failure


def test_known_parameters_and_retained_model() raises:
    var a = ThresholdTail(10)
    var xs: List[Float64] = [8, 10, 11, 11, 11, 11, 16]
    a.update_all[8](xs)
    var model = a.fit()
    assert_equal(model.shape(), 0.0)
    assert_equal(model.scale(), 2.0)
    assert_equal(model.threshold(), 10.0)
    assert_equal(model.rate(), Float64(5) / 7)
    a.update(17)
    assert_equal(a.fit().rate(), 0.75)
    a.reset()
    assert_equal(model.scale(), 2.0)
    var ys: List[Float64] = [11, 11, 11, 11, 11, 17]
    a.update_all(ys)
    assert_equal(a.fit().shape(), 0.1)
    assert_equal(a.fit().scale(), 1.8)


def test_integral_oracle_mirrors_and_merges() raises:
    for s in range(384):
        var a = ThresholdTail(13)
        var b = ThresholdTail[False](-13)
        var c = b.copy()
        var k = 0
        var total = 0
        var square = 0
        for i in range(31 + s % 41):
            var x = (i * 17 + s * 7) % 29 - 4
            a.update(Float64(x + 13))
            if i % 2:
                b.update(-Float64(x + 13))
            else:
                c.update(-Float64(x + 13))
            if x > 0:
                k += 1
                total += x
                square += x * x
        b.merge(c)
        var d = k * square - total * total
        var shape = Float64(d - total * total) / Float64(2 * d)
        var scale = Float64(total * (d + total * total)) / Float64(2 * d * k)
        var high = a.fit()
        var low = b.fit()
        assert_equal(high.shape(), shape)
        assert_equal(low.shape(), shape)
        assert_equal(high.scale(), scale)
        assert_equal(low.scale(), scale)
        assert_equal(high.rate(), low.rate())
        assert_equal(low.threshold(), -13.0)


def test_extreme_scales_and_unrepresentable_variances() raises:
    for factor in [
        bitcast[.float64](UInt64(1)),
        ldexp(Float64(1), -800),
        Float64(1),
        ldexp(Float64(1), 800),
    ]:
        var a = ThresholdTail(0)
        a.update(factor)
        a.update(3 * factor)
        var fit = a.fit()
        assert_equal(fit.shape(), -1.5)
        assert_equal(fit.scale(), 5 * factor)
    var huge = ThresholdTail(0)
    huge.update(Float64.max_finite)
    huge.update(Float64.max_finite / 2)
    with assert_raises(error=Failure.arithmetic_overflow):
        _ = huge.fit()


def test_degenerate_and_invalid_models() raises:
    var a = ThresholdTail(1)
    with assert_raises(error=Failure.insufficient_samples):
        _ = a.fit()
    a.update(2)
    with assert_raises(error=Failure.insufficient_samples):
        _ = a.fit()
    a.update(2)
    with assert_raises(error=Failure.constant_sample):
        _ = a.fit()
    a.update(4)
    _ = a.fit()
    for x in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises(error=Failure.nonfinite_input):
            _ = ParetoTail(x, 1, 0, 1)
        with assert_raises(error=Failure.invalid_fit):
            _ = ParetoTail(0, 1, x, 1)
        with assert_raises(error=Failure.invalid_fit):
            _ = ParetoTail(0, 1, 0, x)
        with assert_raises(error=Failure.invalid_probability):
            _ = ParetoTail(0, x, 0, 1)
    for x in [Float64(0), Float64(-1)]:
        with assert_raises(error=Failure.invalid_fit):
            _ = ParetoTail(0, 1, 0, x)
        with assert_raises(error=Failure.invalid_probability):
            _ = ParetoTail(0, x, 0, 1)
    with assert_raises(error=Failure.invalid_probability):
        _ = ParetoTail(0, 1.1, 0, 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
