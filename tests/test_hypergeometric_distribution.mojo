from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import HypergeometricDistribution, DistributionError
from count_model import check_counts, choose, jumps
from continuous_model import near


def test_all_small_urns() raises:
    for n in range(14):
        for marked in range(n + 1):
            for draws in range(n + 1):
                var d = HypergeometricDistribution(marked, draws, n)
                var count = choose(n, draws)
                var total = 0
                var first = max(0, draws + marked - n)
                var last = min(marked, draws)
                assert_equal(d.quantile(0), first)
                assert_equal(d.quantile(1), last)
                for k in range(-1, n + 2):
                    var m = choose(marked, k) * choose(n - marked, draws - k)
                    total += m
                    near(d.pmf(k), Float64(m) / Float64(count))
                    near(d.cdf(k), Float64(total) / Float64(count))
                    near(d.survival(k), Float64(count - total) / Float64(count))
                assert_equal(total, count)
                for p in [Float64(0.1), 0.5, 0.95]:
                    jumps(d, p)


def test_support_widths_and_tails() raises:
    check_counts(HypergeometricDistribution(0, 0, 0))
    check_counts(HypergeometricDistribution(19, 23, 27))
    check_counts(HypergeometricDistribution(14, 32, 85))
    var d = HypergeometricDistribution(500000, 500000, 1000000)
    near(d.pmf(250000), 2 * d.cdf(250000) - 1)
    assert_true(d.survival(256000) > 0)
    assert_equal(d.quantile(0.5), 250000)
    jumps(d, 1e-100)


def test_invalid() raises:
    for bad in [-1, 11, Int.max]:
        with assert_raises[DistributionError]():
            _ = HypergeometricDistribution(bad, 2, 10)
        with assert_raises[DistributionError]():
            _ = HypergeometricDistribution(2, bad, 10)
    for n in [-1, 1000001, Int.max]:
        with assert_raises[DistributionError]():
            _ = HypergeometricDistribution(0, 0, n)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
