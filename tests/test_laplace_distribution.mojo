from std.math import exp, log, inf, nan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import LaplaceDistribution, ExponentialDistribution
from continuous_model import near
from location_model import symmetric


def test_two_exponential_halves() raises:
    symmetric(LaplaceDistribution(), 0)
    var d = LaplaceDistribution(2, 0.75)
    symmetric(d, 2)
    var e = ExponentialDistribution(1.0 / 0.75)
    for i in range(129):
        var z = Float64(i) / 8
        near(d.pdf(2 - z), 0.5 * e.pdf(z))
        near(d.cdf(2 - z), 0.5 * e.survival(z))
        near(d.survival(2 + z), 0.5 * e.survival(z))
    near(d.inverse_survival(0.25), 2 + 0.75 * log(Float64(2)))
    assert_equal(LaplaceDistribution().pdf(0), 0.5)


def test_extreme() raises:
    var d = LaplaceDistribution(-1e308, 1e308)
    near(d.survival(1e308), 0.5 * exp(Float64(-2)))
    var small = LaplaceDistribution(0, 1e-300)
    near(small.pdf(8e-298), 0.5 * exp(Float64(-800) - log(Float64(1e-300))))
    for bad in [nan[.float64](), inf[.float64]()]:
        with assert_raises():
            _ = LaplaceDistribution(bad)
    for bad in [Float64(0), -1, nan[.float64](), inf[.float64]()]:
        with assert_raises():
            _ = LaplaceDistribution(0, bad)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
