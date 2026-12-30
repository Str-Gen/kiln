from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import nan, inf, exp, expm1, log, log1p
from datastructures import (
    BinomialObservation,
    BinomialDistribution,
    DistributionError,
)
from binomial_model import near, probability


def test_inverts_inclusive_probability() raises:
    for n in range(1, 21):
        for k in range(1, n + 1):
            var obs = BinomialObservation(n, k)
            var last = Float64(0)
            for alpha in [0.001, 0.025, 0.05, 0.5, 0.975]:
                var x = obs.lower_bound(alpha)
                assert_true(last < x and x <= 1)
                near(probability(n, k, x, greater=True), alpha)
                near(BinomialDistribution(n, x).survival(k - 1), alpha)
                last = x


def test_endpoints_and_powers() raises:
    for n in [0, 1, 7, 1000000]:
        assert_equal(BinomialObservation(n, 0).lower_bound(1), Float64(0))
        assert_equal(BinomialObservation(n, 0).lower_bound(0), Float64(0))
        if not n:
            continue
        var full = BinomialObservation(n, n)
        assert_equal(full.lower_bound(0), Float64(0))
        assert_equal(full.lower_bound(1), Float64(1))
        for alpha in [1e-300, 1e-25, 0.05, 0.75]:
            near(full.lower_bound(alpha), exp(log(alpha) / Float64(n)))
            near(
                BinomialObservation(n, 1).lower_bound(alpha),
                -expm1(log1p(-alpha) / Float64(n)),
            )


def test_invalid_observations_and_tails() raises:
    for n in [-1, 1000001]:
        with assert_raises[DistributionError]():
            _ = BinomialObservation(n, 0)
    for k in [-1, 8]:
        with assert_raises[DistributionError]():
            _ = BinomialObservation(7, k)
    for bad in [-0.01, 1.001, nan[.float64](), inf[.float64]()]:
        with assert_raises[DistributionError]():
            _ = BinomialObservation(0, 0).lower_bound(bad)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
