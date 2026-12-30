from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.memory import bitcast
from std.math import nan, inf
from datastructures import (
    BinomialObservation,
    BinomialDistribution,
    DistributionError,
    Alternative,
)
from binomial_model import near, probability


def test_inclusive_discrete_tails() raises:
    for n in range(17):
        for k in range(n + 1):
            var obs = BinomialObservation(n, k)
            for i in range(17):
                var p = Float64(i) / 16
                var left = probability(n, k, p, greater=False)
                var right = probability(n, k, p, greater=True)
                near(obs.p_value(p, Alternative.less), left)
                near(obs.p_value(p, Alternative.greater), right)
                near(obs.p_value(p), min(Float64(1), 2 * min(left, right)))


def test_lanes_and_unaligned_tails() raises:
    var probs: List[Float64] = [
        nan[.float64](),
        0,
        1,
        1e-300,
        0.2,
        0.5,
        0.975,
        0.9999999999999999,
        1,
        0.18,
        0.37,
        0.00001,
        0.68,
        0.88,
        0.23,
        0.58,
        0.73,
        0.25,
    ]
    for k in [0, 1, 3, 7, 17, 28, 29]:
        var obs = BinomialObservation(29, k)
        for alt in [
            Alternative.less,
            Alternative.greater,
            Alternative.two_sided,
        ]:
            comptime for w in [1, 2, 4, 8]:
                for n in range(18):
                    var got = obs.p_values[w](probs[1 : n + 1], alt)
                    assert_equal(len(got), n)
                    for i in range(n):
                        var p = probs[i + 1]
                        var model = BinomialDistribution(29, p)
                        var left = model.cdf(k)
                        var right = model.survival(k - 1)
                        var expected = (
                            left if alt
                            == Alternative.less else right if alt
                            == Alternative.greater else min(
                                Float64(1), 2 * min(left, right)
                            )
                        )
                        near(got[i], expected)
                        near(got[i], obs.p_value(p, alt))


def test_endpoint_counts_and_extreme_probabilities() raises:
    for p in [0.0, 0.1, 0.5, 1.0]:
        assert_equal(BinomialObservation(0, 0).p_value(p), Float64(1))
    near(BinomialObservation(1000000, 1).p_value(1e-300), 2e-294)
    near(BinomialObservation(1000000, 500000).p_value(0.5), Float64(1))
    near(BinomialObservation(10, 0).p_value(0.5), 1.0 / 512)
    near(BinomialObservation(10, 10).p_value(0.5), 1.0 / 512)


def test_doubling_before_underflow() raises:
    # Each one-sided boundary tail is precisely half a subnormal unit.
    var unit = bitcast[.float64](UInt64(1))
    for k in [0, 1075]:
        assert_equal(BinomialObservation(1075, k).p_value(0.5), unit)
    # P(X<=1)=(1+n)*2^-n. The inclusive mass dominates the strict tail.
    var expected = Float64(2050) * bitcast[.float64](UInt64(1) << 50)
    near(BinomialObservation(1024, 1).p_value(0.5), expected)
    near(BinomialObservation(1024, 1023).p_value(0.5), expected)


def test_invalid_probabilities() raises:
    var obs = BinomialObservation(0, 0)
    for bad in [-0.01, 1.001, nan[.float64](), inf[.float64]()]:
        with assert_raises[DistributionError]():
            _ = obs.p_value(bad)
        var v = List[Float64](length=17, fill=0.25)
        v[16] = bad
        with assert_raises[DistributionError]():
            _ = obs.p_values[8](v)
        assert_equal(v[15], Float64(0.25))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
