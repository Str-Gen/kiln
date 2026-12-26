from std.math import atan, pi, nan, inf, nextafter
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import CauchyDistribution
from continuous_model import near
from location_model import symmetric


def test_angles_and_reciprocals() raises:
    var d = CauchyDistribution()
    symmetric(d, 0)
    symmetric(CauchyDistribution(-2, 3), -2)
    near(d.quantile(0.25), -1)
    near(d.quantile(0.75), 1)
    assert_equal(CauchyDistribution(1e300, 1e300).quantile(0.25), 0)
    assert_equal(CauchyDistribution(-1e300, 1e300).inverse_survival(0.25), 0)
    for i in range(-160, 161):
        var x = Float64(i) / 8
        near(d.cdf(x), 0.5 + atan(x) / Float64(pi))
        near(d.pdf(x), Float64(1 / pi) / (1 + x * x))
    for x in [Float64(1e-300), 1e-120, 0.1, 1, 1e20, 1e150]:
        if x >= 1e-150:
            near(d.pdf(x), d.pdf(1 / x) / (x * x))
        else:
            near(d.pdf(x), Float64(1 / pi))


def test_scales() raises:
    var d = CauchyDistribution(-1e308, 1e308)
    near(d.survival(1e308), atan(Float64(0.5)) / Float64(pi))
    near(d.pdf(1e308), Float64(0.2 / pi) * 1e-308)
    var tiny = nextafter(Float64(0), Float64(1))
    var u = CauchyDistribution(0, tiny)
    near(u.inverse_survival(tiny), Float64(1 / pi))
    near(u.quantile(tiny), -Float64(1 / pi))
    near(u.pdf(1e-12), tiny * Float64(1e24 / pi))
    near(
        CauchyDistribution(0, 1e-200).inverse_survival(1e-310),
        Float64(1e110 / pi),
    )
    assert_equal(CauchyDistribution().quantile(tiny), -inf[.float64]())
    for bad in [nan[.float64](), inf[.float64]()]:
        with assert_raises():
            _ = CauchyDistribution(bad)
    for bad in [Float64(0), -1, nan[.float64](), inf[.float64]()]:
        with assert_raises():
            _ = CauchyDistribution(0, bad)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
