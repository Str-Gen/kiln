from std.testing import TestSuite, assert_equal, assert_raises
from std.math import nan, inf, sqrt, nextafter
from datastructures import (
    StudentsTDistribution,
    CauchyDistribution,
    NormalDistribution,
)
from continuous_model import near
from location_model import symmetric


def test_cauchy_and_two_degrees() raises:
    var one = StudentsTDistribution(1)
    var two = StudentsTDistribution(2)
    var c = CauchyDistribution()
    symmetric(StudentsTDistribution(2.5), 0)
    symmetric(one, 0)
    for i in range(-100, 101):
        var x = Float64(i) / 8
        near(one.pdf(x), c.pdf(x))
        near(one.cdf(x), c.cdf(x))
        near(two.pdf(x), 1 / ((2 + x * x) * sqrt(2 + x * x)))
        near(two.cdf(x), 0.5 + 0.5 * x / sqrt(2 + x * x))
    for p in [Float64(1e-300), 1e-140, 0.01, 0.2, 0.75]:
        near(one.quantile(p), c.quantile(p))
        near(two.quantile(p), (2 * p - 1) / sqrt(2 * p * (1 - p)))


def test_extreme_degrees_and_center() raises:
    for bad in [Float64(-1), 0, nan[.float64](), inf[.float64]()]:
        with assert_raises():
            _ = StudentsTDistribution(bad)
    var n = NormalDistribution()
    var large = StudentsTDistribution(1e100)
    for x in [Float64(-32), -1, 0, 1, 15]:
        near(large.cdf(x), n.cdf(x))
        near(large.pdf(x), n.pdf(x))
        near(large.survival(x), n.survival(x))
    var law = StudentsTDistribution(0.5)
    var p = nextafter(Float64(0.5), Float64(1))
    near(law.quantile(p), (p - 0.5) / law.pdf(0))
    near(law.survival(1e300), law.cdf(-1e300))
    near(law.inverse_survival(law.survival(1e300)), 1e300)


def test_overflowed_quantiles_have_opposite_signs() raises:
    var t = StudentsTDistribution(0.03125)
    assert_equal(t.quantile(1e-300), -inf[.float64]())
    assert_equal(t.inverse_survival(1e-300), inf[.float64]())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
