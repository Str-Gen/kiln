from std.testing import TestSuite, assert_raises, assert_equal
from std.math import nan, inf, nextafter, exp, erf, erfc, sqrt, pi
from datastructures import ChiSquaredDistribution
from continuous_model import near, check_positive


def test_squares_and_even_degrees() raises:
    var a = ChiSquaredDistribution(1)
    var b = ChiSquaredDistribution(4)
    check_positive(a)
    check_positive(ChiSquaredDistribution(5.5))
    for x in [Float64(1e-280), 0.125, 1, 2, 16, 256, 1400]:
        var z = sqrt(x / 2)
        near(a.pdf(x), exp(-x * 0.5) / sqrt(2 * Float64(pi) * x))
        near(a.cdf(x), erf(z))
        near(a.survival(x), erfc(z))
        near(b.pdf(x), 0.25 * x * exp(-x * 0.5))
        near(b.survival(x), (1 + x / 2) * exp(-x * 0.5))


def test_degrees_and_limits() raises:
    for bad in [
        Float64(-1),
        0,
        nan[.float64](),
        inf[.float64](),
        nextafter(Float64(0), Float64(1)),
    ]:
        with assert_raises():
            _ = ChiSquaredDistribution(bad)
    assert_equal(ChiSquaredDistribution(0.125).pdf(0), inf[.float64]())
    assert_equal(ChiSquaredDistribution(2).pdf(0), 0.5)
    assert_equal(ChiSquaredDistribution(3).pdf(0), 0.0)
    near(ChiSquaredDistribution(1e12).quantile(0.5), Float64(1e12 - 2.0 / 3))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
