from std.testing import TestSuite, assert_equal, assert_raises
from std.math import nan, inf, exp
from datastructures import (
    NoncentralFDistribution,
    NoncentralBetaDistribution,
    FisherFDistribution,
    DistributionError,
)
from continuous_model import near, check_batches
from noncentral_model import central, round_trip

comptime Law = NoncentralFDistribution


def test_beta_ratio() raises:
    central(Law(3, 4), FisherFDistribution(3, 4))
    var d = Law(3, 7, 5)
    check_batches(d)
    round_trip(d)
    var b = NoncentralBetaDistribution(1.5, 3.5, 5)
    for i in range(1, 141):
        var x = Float64(i) / 7
        var den = 3 * x + 7
        var y = 3 * x / den
        near(d.pdf(x), b.pdf(y) * 21 / (den * den))
        near(d.cdf(x), b.cdf(y))
        near(d.survival(x), b.survival(y))


def test_extreme_odds() raises:
    var d = Law(2, 2, 6)
    for x in [Float64(1e-280), 0.001, 0.75, 5, 1e100]:
        var y = x / (1 + x)
        var h = exp(-3 / (1 + x))
        near(d.cdf(x), y * h)
        near(d.pdf(x), (1 + 3 * y) * h / (1 + x) / (1 + x))
    near(d.survival(1e200), 4e-200)
    near(d.inverse_survival(1e-270), 4e270)
    near(d.quantile(1e-260), exp(Float64(3)) * 1e-260)
    assert_equal(Law(1, 2, 2).pdf(0), inf[.float64]())
    near(d.pdf(0), exp(Float64(-3)))
    assert_equal(Law(3, 8, 2).pdf(0), 0)
    assert_equal(d.inverse_survival(1), 0)
    assert_equal(d.inverse_survival(0), inf[.float64]())


def test_arguments() raises:
    for v in [Float64(-1), nan[.float64](), inf[.float64]()]:
        with assert_raises(error=DistributionError.invalid_degrees):
            _ = Law(v, 1, v)
        with assert_raises(error=DistributionError.invalid_degrees):
            _ = Law(1, v, v)
        with assert_raises(error=DistributionError.invalid_noncentrality):
            _ = Law(1, 2, v)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
