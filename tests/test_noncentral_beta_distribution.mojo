from std.testing import TestSuite, assert_equal, assert_raises
from std.math import nan, inf, exp
from datastructures import (
    BetaDistribution,
    NoncentralBetaDistribution,
    DistributionError,
)
from continuous_model import near, check_batches
from noncentral_model import central, mixture, round_trip

comptime Law = NoncentralBetaDistribution


def test_mixture_and_inverses() raises:
    central(Law(0.75, 3), BetaDistribution(0.75, 3))
    var d = Law(0.75, 3, 7.25)
    check_batches(d)
    mixture[True](d, 0.75, 3, 7.25)
    round_trip(d)
    assert_equal(d.quantile(0), 0)
    assert_equal(d.quantile(1), 1)
    assert_equal(d.inverse_survival(0), 1)
    assert_equal(d.inverse_survival(1), 0)


def test_unit_second_shape() raises:
    var d = Law(4, 1, 16)
    for i in range(1, 101):
        var x = Float64(i) / 100
        var y = x * x * x * x * exp(8 * (x - 1))
        near(d.cdf(x), y)
        near(d.pdf(x), (4 / x + 8) * y)
    var steep = Law(1, 1, 1750)
    for x in [Float64(0.25), 0.9, 0.999, 1.0]:
        near(steep.cdf(x), x * exp(875 * (x - 1)))
        near(steep.pdf(x), (1 + 875 * x) * exp(875 * (x - 1)))


def test_support_and_errors() raises:
    assert_equal(Law(0.25, 1, 2).pdf(0), inf[.float64]())
    near(Law(1, 2, 2).pdf(0), 2 * exp(Float64(-1)))
    assert_equal(Law(2, 1, 6).pdf(1), 5)
    assert_equal(Law(3, 0.5, 8).pdf(1), inf[.float64]())
    assert_equal(Law(1, 2, 5).pdf(2), 0)
    for v in [Float64(-1), nan[.float64](), inf[.float64]()]:
        with assert_raises(error=DistributionError.invalid_shape):
            _ = Law(v, 1, v)
        with assert_raises(error=DistributionError.invalid_shape):
            _ = Law(1, v, v)
        with assert_raises(error=DistributionError.invalid_noncentrality):
            _ = Law(1, 2, v)


def test_subnormal_poisson_products() raises:
    var d = Law(1, 1, 10000)
    var x = Float64(172) / 201
    var h = exp(2500 * (x - 1))
    near(d.cdf(x), x * h * h, rel=2e-10)
    near(d.pdf(x), (1 + 5000 * x) * h * h, rel=2e-10)
    with assert_raises(error=DistributionError.convergence_failure):
        _ = Law(1, 1, 1e200)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
