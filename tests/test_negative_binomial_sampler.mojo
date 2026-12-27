from std.testing import TestSuite, assert_equal, assert_raises
from std.math import nan, inf
from datastructures import (
    NegativeBinomialSampler,
    NegativeBinomialDistribution,
    GeometricSampler,
    MT19937,
    DistributionError,
)
from draw_model import Words, verify_draws


def test_waits_and_mixture() raises:
    for r in [1, 8, 9, 83]:
        for p in [Float64(0.125), 0.5, 0.9]:
            var m = Float64(r) * (1 - p) / p
            var v = m / p
            var k = Int(m)
            verify_draws(
                NegativeBinomialSampler(r, p),
                m,
                v,
                6 / Float64(r) + 1 / v,
                k,
                NegativeBinomialDistribution(Float64(r), p).cdf(k),
            )


def test_geometric_sum_and_overflow() raises:
    for r in [1, 4, 8, 9]:
        var p = Float64(0.375) if r < 9 else Float64(1e-11)
        var count = NegativeBinomialSampler(r, p)
        var wait = GeometricSampler(p)
        var a = MT19937(18)
        var b = a.copy()
        for _ in range(2048):
            var total = 0
            for _ in range(r):
                total += wait.sample(a)
            assert_equal(count.sample(b), total)
        assert_equal(a.next_word(), b.next_word())
    var w = Words(UInt64(1) << 52, UInt64(1) << 52, 0)
    with assert_raises[DistributionError]():
        _ = NegativeBinomialSampler(2, 1e-19).sample(w)
    assert_equal(w.calls, 2)


def test_parameters() raises:
    var w = Words(0, 0, 0)
    assert_equal(NegativeBinomialSampler(1000000, 1).sample(w), 0)
    assert_equal(w.calls, 0)
    for k in [0, -1, 1000001]:
        with assert_raises[DistributionError]():
            _ = NegativeBinomialSampler(k, 0.5)
    for p in [Float64(0), -0.1, 1.1, nan[.float64](), inf[.float64]()]:
        with assert_raises[DistributionError]():
            _ = NegativeBinomialSampler(5, p)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
