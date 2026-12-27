from std.testing import TestSuite, assert_equal, assert_raises
from std.math import nan, inf, exp, sqrt
from datastructures import (
    NoncentralChiSquaredDistribution,
    ChiSquaredDistribution,
    NormalDistribution,
    DistributionError,
)
from continuous_model import near, check_batches
from noncentral_model import central, mixture, round_trip

comptime Law = NoncentralChiSquaredDistribution


def test_shifted_norm() raises:
    var d = Law(1, 4)
    check_batches(d)
    var n = NormalDistribution()
    for i in range(1, 97):
        var t = Float64(i) / 8
        near(d.pdf(t * t), (n.pdf(t - 2) + n.pdf(t + 2)) / (2 * t))
        near(d.cdf(t * t), n.cdf(t - 2) - n.cdf(-t - 2))
        near(d.survival(t * t), n.survival(t - 2) + n.cdf(-t - 2))
    near(
        d.inverse_survival(1e-280),
        (2 + n.inverse_survival(1e-280)) ** 2,
        rel=2e-10,
    )
    near(d.survival(d.inverse_survival(1e-280)), 1e-280, rel=2e-10)


def test_components_and_large_offset() raises:
    central(Law(3), ChiSquaredDistribution(3))
    var d = Law(2.5, 8)
    mixture[False](d, 2.5, 0, 8)
    round_trip(d)
    var large = Law(1, 2500)
    var n = NormalDistribution()
    for x in [Float64(20), 48, 50, 51, 53, 56, 85]:
        near(large.cdf(x * x), n.cdf(x - 50))
        near(large.survival(x * x), n.survival(x - 50))
        near(large.pdf(x * x), n.pdf(x - 50) / (2 * x))


def test_endpoints_and_errors() raises:
    assert_equal(Law(1, 2).pdf(0), inf[.float64]())
    near(Law(2, 4).pdf(0), 0.5 * exp(Float64(-2)))
    assert_equal(Law(4, 8).pdf(0), 0)
    assert_equal(Law(3, 2).pdf(-1), 0)
    assert_equal(Law(3, 2).quantile(0), 0)
    assert_equal(Law(3, 2).quantile(1), inf[.float64]())
    for v in [Float64(-1), nan[.float64](), inf[.float64]()]:
        with assert_raises(error=DistributionError.invalid_degrees):
            _ = Law(v, v)
        with assert_raises(error=DistributionError.invalid_noncentrality):
            _ = Law(2, v)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
