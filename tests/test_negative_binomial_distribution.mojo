from std.testing import TestSuite, assert_equal, assert_raises
from std.math import nan, inf, sqrt
from datastructures import (
    NegativeBinomialDistribution,
    GeometricDistribution,
    DistributionError,
)
from count_model import check_counts, choose, jumps
from continuous_model import near


def test_failures_before_successes() raises:
    for r in range(1, 8):
        for p in [Float64(0.125), 0.5, 0.875]:
            var d = NegativeBinomialDistribution(Float64(r), p)
            var weight = Float64(1)
            for _ in range(r):
                weight *= p
            var cdf = Float64(0)
            for k in range(24):
                var mass = Float64(choose(k + r - 1, k)) * weight
                cdf += mass
                near(d.pmf(k), mass)
                near(d.cdf(k), cdf)
                if r == 1:
                    near(d.survival(k), GeometricDistribution(p).survival(k))
                weight *= 1 - p
            jumps(d, 0.83)


def test_fractional_shape_and_remote_tails() raises:
    var d = NegativeBinomialDistribution(0.5, 0.125)
    var term = sqrt(Float64(0.125))
    for k in range(250):
        near(d.pmf(k), term)
        term *= (Float64(k) + 0.5) * 0.875 / Float64(k + 1)
    check_counts(d)
    check_counts(NegativeBinomialDistribution(17, 0.44))
    check_counts(NegativeBinomialDistribution(1.25, 1))
    var two = NegativeBinomialDistribution(2, 0.5)
    near(two.survival(300), (Float64(1) + 301 * 0.5) * (Float64(0.5) ** 301))
    jumps(two, 1e-250)


def test_adjacent_integer_counts_above_binary64_precision() raises:
    var n = 10000000000000000
    var d = NegativeBinomialDistribution(Float64(n), 0.5)
    assert_equal(d.cdf(n - 1), 0.5)
    assert_equal(d.quantile(0.5), n - 1)
    assert_equal(d.inverse_survival(0.5), n - 1)
    near(d.cdf(n), 0.5 + d.pmf(n))
    near(d.survival(n - 2), 0.5 + d.pmf(n - 1))
    var k = 9999996605887450
    var ratio = Float64(k + n) * 0.5 / Float64(k + 1)
    near(d.pmf(k + 1), d.pmf(k) * ratio)
    var other = NegativeBinomialDistribution(Float64(n), 0.25)
    near(other.cdf(29999991686156124), 1.3903274675560332e-127)
    near(other.survival(30000000000000000), 0.49999999808058804)
    near(
        NegativeBinomialDistribution(Float64(n), 0.75).cdf(3333333333333333),
        0.5000000026596152,
    )


def test_invalid() raises:
    for bad in [Float64(-1), 0, nan[.float64](), inf[.float64]()]:
        with assert_raises[DistributionError]():
            _ = NegativeBinomialDistribution(bad, 0.9)
        with assert_raises[DistributionError]():
            _ = NegativeBinomialDistribution(2, bad)
    with assert_raises[DistributionError]():
        _ = NegativeBinomialDistribution(3, 1.1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
