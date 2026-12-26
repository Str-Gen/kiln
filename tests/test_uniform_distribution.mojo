from std.math import nextafter, inf, nan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import DistributionError, UniformDistribution
from continuous_model import near
from bounded_model import check_bounds, integrate


def test_interval() raises:
    var u = UniformDistribution()
    check_bounds(u, 0, 1)
    var v = UniformDistribution(-3, 5)
    check_bounds(v, -3, 5)
    for i in range(1025):
        var p = Float64(i) / 1024
        var x = 8 * p - 3
        assert_equal(v.pdf(x), 0.125)
        assert_equal(v.cdf(x), p)
        assert_equal(v.survival(x), 1 - p)
        assert_equal(v.quantile(p), x)
        assert_equal(v.inverse_survival(1 - p), x)
        assert_equal(u.quantile(p), p)
    near(integrate(v, -3, 5), 1)


def test_scales() raises:
    var u = UniformDistribution(-1e308, 1e308)
    near(u.pdf(0), 5e-309)
    near(u.cdf(-5e307), 0.25)
    near(u.survival(5e307), 0.25)
    near(u.quantile(0.25), -5e307)
    near(u.inverse_survival(0.25), 5e307)
    assert_equal(u.quantile(0.5), 0.0)
    var v = UniformDistribution(-1e100, 0)
    near(v.inverse_survival(1e-300), -1e-200)
    var w = UniformDistribution(0, 8e-323)
    assert_equal(w.pdf(0), inf[.float64]())
    near(w.cdf(4e-323), 0.5)
    for hi in [Float64(0), -1, nan[.float64](), inf[.float64]()]:
        try:
            _ = UniformDistribution(0, hi)
        except e:
            assert_equal(e, DistributionError.invalid_bounds)
            continue
        raise Error("accepted invalid upper bound")
    with assert_raises():
        _ = UniformDistribution(-inf[.float64](), 1)


def test_adjoining_endpoints() raises:
    for a in [Float64(0), 1.0, -1.0, Float64(1e130), Float64(1e-130)]:
        var b = nextafter(a, inf[.float64]())
        var u = UniformDistribution(a, b)
        assert_equal(u.quantile(0), a)
        assert_equal(u.quantile(1), b)
        assert_equal(u.cdf(a), 0.0)
        assert_equal(u.survival(b), 0.0)
        assert_equal(u.pdf(a), u.pdf(b))
    var v = UniformDistribution(-Float64.max_finite, Float64.max_finite)
    near(v.pdf(0), 0.5 / Float64.max_finite)
    near(v.quantile(0.75), Float64.max_finite * 0.5)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
