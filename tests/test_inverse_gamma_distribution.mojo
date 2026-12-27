from std.testing import TestSuite, assert_equal, assert_raises
from std.math import inf, nan, exp, log, log1p
from datastructures import (
    InverseGammaDistribution,
    InverseChiSquaredDistribution,
)
from continuous_model import near, check_positive


def test_reciprocal_exponential_and_integer_shape() raises:
    for s in [Float64(0.125), 1, 3]:
        var d = InverseGammaDistribution(1, s)
        var pair = InverseGammaDistribution(2, s)
        for x in [Float64(0.001), 0.125, 2, 12, 100]:
            var y = s / x
            near(d.cdf(x), exp(-y))
            near(d.log_cdf(x), -y)
            near(d.pdf(x), (y / x) * exp(-y))
            near(d.log_pdf(x), log(y / x) - y)
            near(pair.cdf(x), (1 + y) * exp(-y))
            near(pair.pdf(x), d.pdf(x) * y)
            near(pair.log_cdf(x), log1p(y) - y)
        for p in [Float64(1e-240), 0.01, 0.875]:
            near(d.quantile(p), -s / log(p))
            near(d.inverse_survival(p), -s / log1p(-p))
    check_positive(InverseGammaDistribution(1.25, 4))


def test_log_tails_beyond_density_range() raises:
    var d = InverseGammaDistribution(2, 1)
    var x = Float64(1e-6)
    assert_equal(d.cdf(x), 0.0)
    near(d.log_cdf(x), log1p(1 / x) - 1 / x)
    near(d.log_pdf(x), -3 * log(x) - 1 / x)
    x = 1e250
    assert_equal(d.survival(x), 0.0)
    near(d.log_survival(x), -2 * log(x) - log(Float64(2)))
    near(d.log_pdf(x), -3 * log(x))
    var tiny = InverseGammaDistribution(0.5, 1e-290)
    near(
        tiny.log_survival(1e180),
        0.5 * log(Float64(4) / 3.141592653589793) - 235 * log(Float64(10)),
    )
    near(tiny.survival(1e180), 1.1283791670955126e-235)
    for z in [Float64(-1), 0]:
        assert_equal(d.log_cdf(z), -inf[.float64]())
        assert_equal(d.log_survival(z), 0.0)
        assert_equal(d.log_pdf(z), -inf[.float64]())


def test_large_shape_and_moments() raises:
    var d = InverseGammaDistribution(5e11, 1.5625e12)
    var x = Float64(3.1249204514996078)
    near(d.pdf(x), 3.9742304031428305e-66)
    near(d.cdf(x), 9.7274441559027433e-73)
    near(d.log_cdf(x), log(Float64(9.7274441559027433e-73)))
    var other = InverseChiSquaredDistribution(7, 2)
    var same = InverseGammaDistribution(3.5, 7)
    for z in [Float64(0.01), 0.5, 3.125, 6, 9, 1e110]:
        near(same.pdf(z), other.pdf(z))
        near(same.survival(z), other.survival(z))
        near(same.cdf(z), other.cdf(z))
    near(same.mean(), 2.8)
    near(same.variance(), 2.8 * 2.8 / 1.5)
    assert_equal(InverseGammaDistribution(1).mean(), inf[.float64]())
    assert_equal(InverseGammaDistribution(2).variance(), inf[.float64]())
    for bad in [Float64(0), -1, inf[.float64](), nan[.float64]()]:
        with assert_raises():
            _ = InverseGammaDistribution(bad)
        with assert_raises():
            _ = InverseGammaDistribution(1, bad)
    with assert_raises():
        _ = d.log_survival(inf[.float64]())
    with assert_raises():
        _ = d.log_pdf(nan[.float64]())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
