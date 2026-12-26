from std.testing import TestSuite, assert_equal, assert_raises
from std.math import nan, inf, sqrt, exp, log, nextafter
from datastructures import (
    RayleighDistribution,
    DistributionError,
    ChiSquaredDistribution,
)
from continuous_model import near, check_positive


def test_gaussian_radius() raises:
    var d = RayleighDistribution(3)
    check_positive(d)
    var chi = ChiSquaredDistribution(2)
    assert_equal(d.pdf(0), 0)
    for i in range(117):
        var x = Float64(i)
        var r = x / 3
        # Split the exponential to keep subnormal tail values.
        var half = exp(-r * r / 4)
        near(d.pdf(x), (x / 9 * half) * half)
        near(d.cdf(x), chi.cdf(r * r))
        near(d.survival(x), chi.survival(r * r))
    near(d.quantile(0.5), 3 * sqrt(2 * log(Float64(2))))


def test_tiny_probability_and_scale() raises:
    var d = RayleighDistribution()
    var tiny = nextafter(Float64(0), Float64(1))
    near(d.quantile(tiny), sqrt(2 * tiny))
    near(d.cdf(1e-150), 5e-301)
    near(d.inverse_survival(1e-300), sqrt(-2 * log(Float64(1e-300))))
    near(RayleighDistribution(1e-200).pdf(1e-300), 1e100)
    for v in [Float64(-1), 0, nan[.float64](), inf[.float64]()]:
        with assert_raises(error=DistributionError.invalid_scale):
            _ = RayleighDistribution(v)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
