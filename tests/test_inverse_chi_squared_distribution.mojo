from std.testing import TestSuite, assert_equal, assert_raises
from std.math import nan, inf, exp, log, log1p
from datastructures import ChiSquaredDistribution, InverseChiSquaredDistribution
from continuous_model import near, check_positive


def test_unscaled_and_scaled() raises:
    var reciprocal = InverseChiSquaredDistribution(5)
    var chi = ChiSquaredDistribution(5)
    var scaled = InverseChiSquaredDistribution(5, 2)
    check_positive(reciprocal)
    check_positive(scaled)
    for x in [Float64(0.001), 0.25, 1, 10, 1e120]:
        near(reciprocal.cdf(x), chi.survival(1 / x))
        near(reciprocal.survival(x), chi.cdf(1 / x))
        near(reciprocal.pdf(x), chi.pdf(1 / x) / (x * x))
        near(scaled.cdf(10 * x), reciprocal.cdf(x))
    for p in [Float64(1e-160), 0.01, 0.1, 0.5, 0.99]:
        near(reciprocal.quantile(p), 1 / chi.inverse_survival(p))
        near(scaled.inverse_survival(p), 10 / chi.quantile(p))


def test_limits_and_inverse_exponential() raises:
    for bad in [Float64(-1), 0, nan[.float64](), inf[.float64]()]:
        with assert_raises():
            _ = InverseChiSquaredDistribution(bad)
        with assert_raises():
            _ = InverseChiSquaredDistribution(1, bad)
    assert_equal(InverseChiSquaredDistribution().pdf(0), 0.0)
    var d = InverseChiSquaredDistribution(2, 3)
    for x in [Float64(1), 4, 1e10, 1e100]:
        near(d.cdf(x), exp(-3 / x))
        near(d.pdf(x), (3 / (x * x)) * exp(-3 / x))
    for p in [Float64(1e-220), 0.125, 0.875]:
        near(d.quantile(p), -3 / log(p))
        near(d.inverse_survival(p), -3 / log1p(-p))
    var small = InverseChiSquaredDistribution(1, 1e-220)
    near(small.survival(small.inverse_survival(1e-210)), 1e-210)


def test_centered_reciprocal() raises:
    var d = InverseChiSquaredDistribution(1e12, 3.125)
    var x = Float64(3.1249204514996078)
    near(d.pdf(x), 3.9742304031428305e-66)
    near(d.cdf(x), 9.7274441559027433e-73)
    near(d.quantile(1e-32), 3.1249476033865493)
    near(d.inverse_survival(1e-32), 3.1250523977890166)


def test_mixed_underflow_lanes() raises:
    var d = InverseChiSquaredDistribution(0.25, 1e-120)
    var ps: List[Float64] = [0.1, 1e-220, 0.875, 1e-38, 0.001, 0.75, 0.2, 0.5]
    var expected = d.quantile_many[1, True](ps)
    comptime for w in [2, 4, 8]:
        assert_equal(d.quantile_many[w, True](ps), expected)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
