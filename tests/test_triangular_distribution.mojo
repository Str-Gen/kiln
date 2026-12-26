from std.math import nextafter, inf, nan, sqrt
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import DistributionError, TriangularDistribution
from continuous_model import near
from bounded_model import check_bounds, integrate


def test_triangle() raises:
    check_bounds(TriangularDistribution(), -1, 1)
    var d = TriangularDistribution(0, 3, 8)
    check_bounds(d, 0, 8)
    near(integrate(d, 0, 3), 0.375)
    near(integrate(d, 3, 8), 0.625)
    assert_equal(d.pdf(3), 0.25)
    assert_equal(d.cdf(3), 0.375)
    assert_equal(d.quantile(0.375), 3.0)
    near(d.inverse_survival(0.625), 3)
    for i in range(257):
        var x = Float64(i) / 32
        var y = 8 - x
        near(d.pdf(x), min(x / 12, y / 20))
        near(
            d.cdf(x),
            integrate(d, 0, min(x, Float64(3)))
            + integrate(d, 3, max(x, Float64(3))),
        )


def test_endpoint_modes_and_tails() raises:
    var a = TriangularDistribution(0, 0, 1)
    var b = TriangularDistribution(0, 1, 1)
    check_bounds(a, 0, 1)
    check_bounds(b, 0, 1)
    for x in [Float64(0), 1e-300, 1e-20, 0.125, 0.5, 0.9999999999999999, 1]:
        near(a.pdf(x), 2 * (1 - x))
        near(b.pdf(x), 2 * x)
        near(a.quantile(x), x / (1 + sqrt(1 - x)))
        near(b.quantile(x), sqrt(x))
        near(a.cdf(x), x * (2 - x))
        near(b.survival(x), (1 - x) * (1 + x))
    var wide = TriangularDistribution(-1e308, 0, 1e308)
    near(wide.pdf(0), 1e-308)
    near(wide.cdf(-5e307), 0.125)
    near(wide.quantile(0.125), -5e307)
    near(wide.inverse_survival(0.125), 5e307)
    near(TriangularDistribution(0, 0, 1e300).quantile(1e-300), 0.5)
    near(TriangularDistribution(0, 1e-150, 1e150).quantile(1e-302), 1e-151)
    for mode in [Float64(-1), 1.01, inf[.float64](), nan[.float64]()]:
        try:
            _ = TriangularDistribution(0, mode, 1)
        except e:
            assert_equal(e, DistributionError.invalid_mode)
            continue
        raise Error("accepted invalid mode")
    with assert_raises():
        _ = TriangularDistribution(1, 1, 1)


def test_subnormal_probability_large_support() raises:
    var tiny = nextafter(Float64(0), Float64(1))
    var law = TriangularDistribution(0, 1e-20, 1e300)
    near(law.quantile(tiny), sqrt(tiny) * 1e140)
    var reflected = TriangularDistribution(-1e300, -1e-20, 0)
    near(reflected.inverse_survival(tiny), -sqrt(tiny) * 1e140)
    near(TriangularDistribution(0, 0, 1e300).quantile(tiny), tiny * 5e299)
    var v = TriangularDistribution(-1e-120, -1e-220, 0)
    near(v.survival(-1.25e-148), 2.5e-28)
    near(v.inverse_survival(1e-60), -5e-181)
    var adjacent = TriangularDistribution(0, tiny, 1)
    near(adjacent.pdf(tiny), 2)
    near(adjacent.cdf(tiny), tiny)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
