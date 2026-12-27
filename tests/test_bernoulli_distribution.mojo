from std.testing import TestSuite, assert_equal, assert_raises
from std.math import nan, inf, nextafter
from datastructures import (
    BernoulliDistribution,
    CountDistribution,
    DistributionError,
    BinomialDistribution,
)
from count_model import check_counts


def test_binary_trial() raises:
    for p in [Float64(0), 0.25, 0.75, 1, 1e-300]:
        var d = BernoulliDistribution(p)
        check_counts(d)
        var b = BinomialDistribution(1, p)
        for k in range(-2, 4):
            assert_equal(d.pmf(k), b.pmf(k))
            assert_equal(d.cdf(k), b.cdf(k))
            assert_equal(d.survival(k), b.survival(k))
    var coin = BernoulliDistribution(0.5)
    assert_equal(coin.quantile(0.5), 0)
    assert_equal(coin.quantile(nextafter(Float64(0.5), Float64(1))), 1)
    assert_equal(coin.inverse_survival(0.5), 0)
    for p in [Float64(-1), 1.2, nan[.float64](), inf[.float64]()]:
        with assert_raises[DistributionError]():
            _ = BernoulliDistribution(p)


@fieldwise_init
struct _UniformFour(CountDistribution):
    def support(self) -> Tuple[Int, Optional[Int]]:
        return 2, Optional(5)

    def mass_lanes[
        w: Int
    ](self, k: SIMD[.int64, w]) raises DistributionError -> SIMD[.float64, w]:
        return (k.ge(2) & k.le(5)).cast[.float64]() * 0.25

    def tail_lanes[
        w: Int
    ](self, k: SIMD[.int64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        comptime V = SIMD[.float64, w]
        var p = min(V(1), max(V(0), (k.cast[.float64]() - 1) * 0.25))
        return p, 1 - p


def test_custom_distribution() raises:
    var d = _UniformFour()
    check_counts(d)
    assert_equal(d.quantile(0.5), 3)
    assert_equal(d.inverse_survival(0.25), 4)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
