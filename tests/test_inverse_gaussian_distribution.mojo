from std.math import inf, nan, exp, erfc, sqrt, pi
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import InverseGaussianDistribution
from continuous_model import near, check_positive


def test_two_normal_terms_and_scaling() raises:
    var root = sqrt(Float64(2))
    for k in [Float64(0.25), 1, 2.5, 7]:
        var d = InverseGaussianDistribution(1, k)
        for x in [Float64(0.025), 0.4, 1, 1.5, 4, 12]:
            var a = sqrt(k / x) * (x - 1)
            var b = sqrt(k / x) * (x + 1)
            var t = 0.5 * exp(2 * k) * erfc(b / root)
            near(d.pdf(x), sqrt(k / (2 * pi * x * x * x)) * exp(-0.5 * a * a))
            near(d.cdf(x), 0.5 * erfc(-a / root) + t)
            near(d.survival(x), 0.5 * erfc(a / root) - t)
            for s in [Float64(1e-200), 1e200]:
                var scaled = InverseGaussianDistribution(s, s * k)
                near(s * scaled.pdf(s * x), d.pdf(x))
                near(scaled.survival(s * x), d.survival(x))
                near(scaled.cdf(s * x), d.cdf(x))
    check_positive(InverseGaussianDistribution(1.25, 4))


def test_cancelling_small_survivor_and_concentration() raises:
    var d = InverseGaussianDistribution(1, 1e-32)
    near(d.survival(1), sqrt(Float64(2) / pi) * 1e-16)
    near(d.survival(1e8), sqrt(Float64(2) / pi) * 1e-20)
    var far = InverseGaussianDistribution(1, 1e-24)
    near(far.survival(1.296e27), 6.4447440742923e-311)
    var tight = InverseGaussianDistribution(1, 1e8)
    near(tight.pdf(1), 1e4 / sqrt(Float64(2) * pi))
    assert_true(tight.cdf(1) > 0.5)
    for p in [Float64(1e-220), 1e-65, 1e-15, 0.25, 0.5]:
        near(d.survival(d.inverse_survival(p)), p)
        near(d.cdf(d.quantile(p)), p)
        near(tight.cdf(tight.quantile(p)), p, rel=1e-9)
        near(tight.survival(tight.inverse_survival(p)), p, rel=1e-9)


def test_integrate_density_and_check_parameters() raises:
    var d = InverseGaussianDistribution(2, 4)
    var mass = Float64(0)
    var first = Float64(0)
    var second = Float64(0)
    for j in range(8192):
        var x = (Float64(j) + 0.5) / 64
        var f = d.pdf(x) / 64
        mass += f
        first += x * f
        second += x * x * f
    near(mass, 1)
    near(first, d.mean())
    near(second - first * first, d.variance())
    near(d.variance(), 2)
    assert_equal(d.pdf(0), 0.0)
    for bad in [Float64(-3), 0, nan[.float64](), inf[.float64]()]:
        with assert_raises():
            _ = InverseGaussianDistribution(bad, 1)
        with assert_raises():
            _ = InverseGaussianDistribution(1, bad)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
