from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from std.math import nan, inf, exp, log, nextafter
from datastructures import (
    GeneralizedExtremeValueDistribution,
    ExtremeValueDistribution,
    DistributionError,
)
from continuous_model import near, check_batches

comptime G = GeneralizedExtremeValueDistribution


def test_gumbel_limit() raises:
    var reference = ExtremeValueDistribution(2, 3)
    for shape in [Float64(0), 1e-24, -1e-24, nextafter(Float64(0), Float64(1))]:
        var d = G(2, 3, shape)
        check_batches(d)
        for i in range(-3, 9):
            var x = Float64(i)
            near(d.pdf(x), reference.pdf(x))
            near(d.cdf(x), reference.cdf(x))
            near(d.survival(x), reference.survival(x))
        for p in [Float64(1e-280), 0.125, 0.5, 0.875]:
            near(d.quantile(p), reference.quantile(p))
            near(d.inverse_survival(p), reference.inverse_survival(p))


def test_support_and_exponential_identity() raises:
    var d = G(1, 2, -1)
    check_batches(d)
    assert_equal(d.quantile(0), -inf[.float64]())
    assert_equal(d.quantile(1), 3)
    assert_equal(d.inverse_survival(0), 3)
    assert_equal(d.pdf(3), 0.5)
    assert_equal(d.pdf(3.1), 0)
    assert_equal(d.survival(3), 0)
    for i in range(101):
        var x = Float64(3) - Float64(i) / 5
        near(d.cdf(x), exp((x - 3) * 0.5))
        near(d.pdf(x), exp((x - 3) * 0.5) * 0.5)
    assert_equal(G(1, 2, -2).pdf(2), inf[.float64]())
    assert_equal(G(1, 2, -0.5).pdf(5), 0)
    var pos = G(1, 2, 0.5)
    check_batches(pos)
    assert_equal(pos.quantile(0), -3)
    assert_equal(pos.inverse_survival(1), -3)
    assert_equal(pos.pdf(-3), 0)
    assert_equal(pos.cdf(-4), 0)
    near(pos.survival(1e100), 1.6e-199)


def test_near_endpoint_and_far_tails() raises:
    var d = G(0, 1, -1)
    var below = nextafter(Float64(1), Float64(0))
    near(d.survival(below), 1 - below)
    near(G(0, 1, 1).inverse_survival(1e-300), 1e300)
    near(G(0, 1e-300, 2).inverse_survival(1e-250), 5e199)
    for shape in [Float64(-0.2), 0.4, 1.5]:
        var test = G(-2, 3, shape)
        var q = test.quantile(1e-300)
        if shape == 1.5:
            # A probability step at the nearest Float64 is 1.86e-309.
            # Check the rounded quantile and both adjacent values instead.
            assert_equal(q, Float64(-3.9998898398342919))
            assert_true(test.cdf(nextafter(q, Float64(-4))) < 1e-300)
            assert_true(test.cdf(q) > 1e-300)
            assert_true(test.cdf(nextafter(q, Float64(0))) > test.cdf(q))
        else:
            near(test.cdf(q), 1e-300)
        if shape > 0:
            near(test.survival(test.inverse_survival(1e-120)), 1e-120)
    near(G(-1, 1, -1).inverse_survival(1e-100), -1e-100)
    near(G(-1, 1, -1).survival(-1e-100), 1e-100)
    near(G(0, 1e-310, 1).survival(5), 2e-311)
    near(G(0, 1, 1e200).pdf(1e120), 3.678e-321)
    for bad in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises(error=DistributionError.invalid_shape):
            _ = G(0, 1, bad)
        with assert_raises(error=DistributionError.invalid_scale):
            _ = G(0, 0, bad)
        with assert_raises(error=DistributionError.invalid_location):
            _ = G(bad, 0, bad)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
