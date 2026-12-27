from std.math import nextafter, inf, nan, sqrt, cos, sin, asin, pi
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import ArcsineDistribution
from continuous_model import near
from bounded_model import check_bounds


def test_angular_measure() raises:
    var d = ArcsineDistribution()
    check_bounds(d, 0, 1)
    var e = ArcsineDistribution(-1, 1)
    check_bounds(e, -1, 1)
    assert_equal(d.pdf(0), inf[.float64]())
    assert_equal(d.pdf(1), inf[.float64]())
    var integral = Float64(0)
    for i in range(256):
        var z = (Float64(i) + 0.5) / 256
        var t = z * Float64(pi)
        var x = -cos(t)
        var y = (x + 1) * 0.5
        near(d.cdf(y), 2 * asin(sqrt(y)) / Float64(pi))
        near(e.cdf(x), z)
        near(e.survival(x), 1 - z)
        near(e.pdf(x), d.pdf(y) / 2)
        near(e.quantile(z), x)
        integral += e.pdf(x) * sin(t)
    near(integral * Float64(pi) / 256, 1)


def test_extremes() raises:
    var v = ArcsineDistribution(0, 1e300)
    near(v.cdf(1e-200), Float64(2 / pi) * 1e-250)
    near(v.pdf(1e-200), Float64(1 / pi) * 1e-50)
    near(v.quantile(1e-250), Float64(pi * pi / 4) * 1e-200)
    var r = ArcsineDistribution(-1e300, 0)
    near(r.inverse_survival(1e-250), -Float64(pi * pi / 4) * 1e-200)
    var wide = ArcsineDistribution(-1e308, 1e308)
    near(wide.pdf(0), Float64(1 / pi) * 1e-308)
    near(wide.cdf(-5e307), 1.0 / 3)
    near(wide.survival(5e307), 1.0 / 3)
    assert_equal(wide.quantile(0.5), 0.0)
    for lo in [Float64(1), 3, nan[.float64](), -inf[.float64]()]:
        with assert_raises():
            _ = ArcsineDistribution(lo, 1)


def test_subnormal_and_tiny_tails() raises:
    var tiny = nextafter(Float64(0), Float64(1))
    var d = ArcsineDistribution(0, 1e300)
    assert_equal(d.pdf(-0.0), inf[.float64]())
    near(d.cdf(tiny), sqrt(tiny) * Float64(2 / pi) * 1e-150)
    near(d.pdf(tiny), Float64(1 / pi) / sqrt(tiny) * 1e-150)
    var e = ArcsineDistribution(-1e-120, 0)
    near(e.survival(-1e-240), Float64(2 / pi) * 1e-60)
    near(e.inverse_survival(1e-60), -Float64(pi * pi / 4) * 1e-240)
    assert_equal(e.quantile(0), -1e-120)
    assert_equal(e.inverse_survival(0), 0.0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
