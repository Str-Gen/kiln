from std.testing import TestSuite, assert_equal, assert_raises
from std.math import nan, inf, exp, sqrt
from datastructures import (
    NoncentralTDistribution,
    NoncentralFDistribution,
    NormalDistribution,
    StudentsTDistribution,
    DistributionError,
)
from continuous_model import near, check_batches
from noncentral_model import central, round_trip

comptime Law = NoncentralTDistribution


def test_square_and_reflection() raises:
    central(Law(5), StudentsTDistribution(5))
    var d = Law(7.5, 2)
    var reflected = Law(7.5, -2)
    var f = NoncentralFDistribution(1, 7.5, 4)
    check_batches(d)
    round_trip(d)
    round_trip(reflected)
    for i in range(1, 101):
        var x = Float64(i) / 8
        near(d.pdf(x), reflected.pdf(-x))
        near(d.cdf(x), reflected.survival(-x))
        near(d.survival(x) + d.cdf(-x), f.survival(x * x))
        near((d.pdf(x) + d.pdf(-x)) / (2 * x), f.pdf(x * x))
    for p in [Float64(1e-200), 1e-50, 0.2, 0.95]:
        near(d.quantile(p), -reflected.inverse_survival(p))
        near(d.cdf(d.quantile(p)), p, rel=2e-10)


def test_two_degrees_and_limits() raises:
    var n = NormalDistribution()
    for delta in [Float64(-2), 0.25, 4]:
        var d = Law(2, delta)
        near(d.cdf(0), n.cdf(-delta))
        near(
            d.pdf(0), StudentsTDistribution(2).pdf(0) * exp(-delta * delta / 2)
        )
        for i in range(65):
            var x = Float64(i) / 8
            var y = x / sqrt(2 + x * x)
            near(
                d.cdf(x),
                n.cdf(-delta)
                + y * exp(-delta * delta / (2 + x * x)) * n.cdf(delta * y),
            )
    var far = Law(1, 1)
    near(far.survival(far.inverse_survival(1e-300)), 1e-300, rel=2e-10)
    near(far.cdf(far.quantile(1e-300)), 1e-300, rel=2e-10)
    assert_equal(Law(0.5, -1).quantile(1e-300), -inf[.float64]())
    assert_equal(far.quantile(0), -inf[.float64]())
    assert_equal(far.quantile(1), inf[.float64]())


def test_arguments() raises:
    with assert_raises(error=DistributionError.invalid_degrees):
        _ = Law(0, -1)
    for v in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises(error=DistributionError.invalid_degrees):
            _ = Law(v, v)
        with assert_raises(error=DistributionError.invalid_noncentrality):
            _ = Law(3, v)


def test_narrow_transitions_and_log_radius_checks() raises:
    # Integrate the conditional normal over log(sqrt(V/df)) separately.
    near(Law(0.125, -40).survival(-4), 2.0941959528309193e-5, rel=2e-10)
    near(Law(1.1, 24).cdf(9), 0.006476073301762966, rel=2e-10)
    near(Law(16, 96).cdf(69), 0.013783552120376071, rel=2e-10)
    near(Law(100, 24).cdf(-100), 1.5339225636530493e-290, rel=2e-10)
    near(Law(7, 96).pdf(6), 9.44836e-318)
    var d = Law(1e100, -4)
    var n = NormalDistribution(-4, 1)
    for x in [Float64(-40), -8, -4, 0, 20]:
        near(d.pdf(x), n.pdf(x))
        near(d.cdf(x), n.cdf(x))
    near(d.inverse_survival(1e-150), n.inverse_survival(1e-150))
    with assert_raises(error=DistributionError.convergence_failure):
        _ = Law(2, 1e100)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
