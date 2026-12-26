from std.math import inf, nan, sqrt, pi, asin
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import BetaDistribution
from continuous_model import near
from bounded_model import check_bounds, integrate


def test_beta_models() raises:
    var u = BetaDistribution()
    var d = BetaDistribution(2, 3)
    var a = BetaDistribution(0.5, 0.5)
    var e = BetaDistribution(3, 2)
    check_bounds(u, 0, 1)
    check_bounds(d, 0, 1)
    check_bounds(a, 0, 1)
    for i in range(257):
        var x = Float64(i) / 256
        var y = 1 - x
        near(u.pdf(x), 1)
        near(u.cdf(x), x)
        near(u.inverse_survival(x), y)
        near(d.pdf(x), 12 * x * y * y)
        near(d.cdf(x), x * x * (6 - 8 * x + 3 * x * x))
        near(d.survival(x), y * y * y * (1 + 3 * x))
        near(d.quantile(x), 1 - e.inverse_survival(x))
        near(a.cdf(x), 2 * asin(sqrt(x)) / Float64(pi))
    near(integrate(d, 0, 1), 1)


def test_limits() raises:
    var d = BetaDistribution(0.5, 1)
    assert_equal(d.pdf(0), inf[.float64]())
    assert_equal(d.pdf(1), 0.5)
    near(d.pdf(1e-300), 5e149)
    near(d.cdf(1e-300), 1e-150)
    near(d.quantile(1e-150), 1e-300)
    var u = BetaDistribution(1, 0.5)
    assert_equal(u.pdf(0), 0.5)
    assert_equal(u.pdf(1), inf[.float64]())
    near(u.quantile(1e-300), 2e-300)
    var v = BetaDistribution(1e12, 1e12)
    near(v.cdf(0.5), 0.5)
    near(v.pdf(0.5), 2e6 / sqrt(Float64(pi)))
    near(v.inverse_survival(0.5), 0.5)
    for bad in [Float64(0), -1, inf[.float64](), nan[.float64]()]:
        with assert_raises():
            _ = BetaDistribution(bad, 1)
        with assert_raises():
            _ = BetaDistribution(1, bad)


def test_tiny_lower_inverse_and_concentration() raises:
    var d = BetaDistribution(3.125, 0.125)
    for p in [Float64(1e-300), 1e-200, 1e-150, 1e-50]:
        near(d.cdf(d.quantile(p)), p)
    var v = BetaDistribution(1e200, 1e200)
    near(v.pdf(0.5), 2e100 / sqrt(Float64(pi)))
    assert_equal(v.pdf(0.25), 0.0)
    near(v.cdf(0.5), 0.5)
    var u = BetaDistribution(1e-100, 1e-100)
    near(u.cdf(0.5), 0.5)
    near(u.pdf(0.5), 2e-100)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
