from std.testing import TestSuite, assert_equal, assert_raises
from std.math import nan, inf
from datastructures import (
    BinomialSampler,
    BinomialDistribution,
    DistributionError,
    MT19937,
)
from draw_model import Words, verify_draws


def test_point_masses_and_parameters() raises:
    var w = Words(0, 0, 0)
    assert_equal(BinomialSampler(0, 0.9).sample(w), 0)
    assert_equal(BinomialSampler(31, 0).sample(w), 0)
    assert_equal(BinomialSampler(2147483647, 1).sample(w), 2147483647)
    assert_equal(w.calls, 0)
    for p in [Float64(-0.1), 1.1, nan[.float64](), inf[.float64]()]:
        with assert_raises[DistributionError]():
            _ = BinomialSampler(2, p)
    for n in [-1, 2147483648]:
        with assert_raises[DistributionError]():
            _ = BinomialSampler(n, 0.25)


def test_midpoints_and_reflection() raises:
    # Each midpoint in 32 uniform cells gives a fair five-coin count.
    var law = BinomialSampler(5, 0.5)
    var hist = Array[Int, 6](fill=0)
    for i in range(32):
        var w = Words(UInt64(2 * i + 1) << 47, 0, 0)
        hist[law.sample(w)] += 1
        assert_equal(w.calls, 1)
    var expected: Array[Int, 6] = [1, 5, 10, 10, 5, 1]
    assert_equal(hist, expected)
    for n in [5, 99, 5000, 2147483647]:
        var a = MT19937(573)
        var b = a.copy()
        var left = BinomialSampler(n, 0.25)
        var right = BinomialSampler(n, 0.75)
        for _ in range(4096):
            assert_equal(left.sample(a) + right.sample(b), n)
        assert_equal(a.next_word(), b.next_word())
    var bad = Words(Words.max_word, 0, 0)
    with assert_raises[DistributionError]():
        _ = BinomialSampler(1000, 0.5).sample(bad)
    assert_equal(bad.calls, 512)


def test_both_sides_of_inversion() raises:
    for n in [17, 42, 43, 4096]:
        for p in [Float64(0.25), 0.5, 0.875]:
            var mean = Float64(n) * p
            var v = mean * (1 - p)
            var k = Int(mean)
            verify_draws(
                BinomialSampler(n, p),
                mean,
                v,
                (1 - 6 * p * (1 - p)) / v,
                k,
                BinomialDistribution(n, p).cdf(k),
                n,
            )
    var limit = 2147483647
    verify_draws(
        BinomialSampler(limit, 0.5),
        Float64(limit) * 0.5,
        Float64(limit) * 0.25,
        -2 / Float64(limit),
        limit // 2,
        0.5,
        limit,
    )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
