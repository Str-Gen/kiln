from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import pi, inf, nan, cos, exp
from datastructures import VonMisesDistribution
from continuous_model import near, check_batches


def test_linear_uniform_limit_and_support() raises:
    var d = VonMisesDistribution(0.5, 0)
    var lo = Float64(0.5) - pi
    var hi = Float64(0.5) + pi
    for i in range(65):
        var p = Float64(i) / 64
        var x = lo + 2 * pi * p
        near(d.pdf(x), 1 / (2 * pi))
        near(d.cdf(x), p)
        near(d.survival(x), 1 - p)
        near(d.quantile(p), x)
        near(d.inverse_survival(1 - p), x)
    assert_equal(d.quantile(0), lo)
    assert_equal(d.quantile(1), hi)
    assert_equal(d.cdf(lo), 0.0)
    assert_equal(d.survival(hi), 0.0)
    assert_equal(d.pdf(hi + 0.001), 0.0)
    assert_equal(d.pdf(lo - 0.001), 0.0)
    near(d.variance(), 1)
    check_batches(d)


def test_angular_moments_and_symmetry() raises:
    var mu = Float64(-0.25)
    for k in [Float64(0.1), 1, 3, 33, 900]:
        var d = VonMisesDistribution(mu, k)
        var mass = Float64(0)
        var var_c = Float64(0)
        var center = d.pdf(mu)
        for i in range(4096):
            var x = (Float64(i) + 0.5) * pi / 4096
            var p = d.pdf(mu + x) * 2 * pi / 4096
            mass += p
            var_c += p * (1 - cos(x))
        near(mass, 1)
        near(var_c, d.variance())
        assert_equal(d.mean(), mu)
        assert_equal(d.cdf(mu), 0.5)
        for x in [Float64(0.001), 0.01, 0.25, 1.5, 3.0]:
            near(d.pdf(mu - x), center * exp(k * (cos(x) - 1)))
            near(d.cdf(mu - x), d.survival(mu + x))
        for p in [Float64(0.05), 0.1, 0.75]:
            near(d.quantile(p) + d.inverse_survival(p), 2 * mu)
    check_batches(VonMisesDistribution(0.125, 4))


def test_concentrated_direct_tails() raises:
    var d = VonMisesDistribution(0, 1500)
    assert_true(d.pdf(0) > 15 and d.pdf(0) < 16)
    for p in [Float64(1e-290), 1e-140, 1e-20, 0.025]:
        near(d.survival(d.inverse_survival(p)), p)
        near(d.cdf(d.quantile(p)), p)
    assert_equal(d.quantile(0.5), 0.0)
    assert_equal(d.inverse_survival(0.5), 0.0)
    for bad in [nan[.float64](), inf[.float64]()]:
        with assert_raises():
            _ = VonMisesDistribution(bad, 0)
        with assert_raises():
            _ = VonMisesDistribution(0, bad)
    with assert_raises():
        _ = VonMisesDistribution(0, -0.01)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
