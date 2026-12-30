from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import abs, nan, inf, exp, expm1, log, log1p
from datastructures import (
    BinomialObservation,
    BinomialDistribution,
    DistributionError,
)
from binomial_model import near, probability


def test_inverts_inclusive_cdf() raises:
    for n in range(1, 21):
        for k in range(n):
            var obs = BinomialObservation(n, k)
            var last = Float64(1)
            for alpha in [0.001, 0.025, 0.05, 0.5, 0.975]:
                var x = obs.upper_bound(alpha)
                assert_true(last > x and x >= 0)
                near(probability(n, k, x, greater=False), alpha)
                near(BinomialDistribution(n, x).cdf(k), alpha)
                var other = BinomialObservation(n, n - k)
                assert_true(abs(1 - x - other.lower_bound(alpha)) < 1e-14)
                last = x


def test_extremes() raises:
    for n in [0, 1, 7, 1000000]:
        assert_equal(BinomialObservation(n, n).upper_bound(1), Float64(1))
        assert_equal(BinomialObservation(n, n).upper_bound(0), Float64(1))
        if not n:
            continue
        var zero = BinomialObservation(n, 0)
        assert_equal(zero.upper_bound(0), Float64(1))
        assert_equal(zero.upper_bound(1), Float64(0))
        for alpha in [1e-300, 1e-25, 0.05, 0.75, 0.9999999999999999]:
            near(zero.upper_bound(alpha), -expm1(log(alpha) / Float64(n)))
            near(
                BinomialObservation(n, n - 1).upper_bound(alpha),
                exp(log1p(-alpha) / Float64(n)),
            )


def test_validate_before_trivial_answer() raises:
    for bad in [-0.01, 1.001, nan[.float64](), inf[.float64]()]:
        with assert_raises[DistributionError]():
            _ = BinomialObservation(5, 5).upper_bound(bad)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
