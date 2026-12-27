from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import nan, inf, nextafter
from datastructures import (
    BetaSampler,
    BetaDistribution,
    GammaSampler,
    MT19937,
    DistributionError,
)
from draw_model import Words
from real_draw_model import check_real_draws
from continuous_model import near


def test_moments_and_quantile() raises:
    for a in [Float64(0.25), 1, 3, 200]:
        for b in [Float64(0.5), 1, 10]:
            var n = a + b
            var m = a / n
            var v = (a * b) / (n * n * (n + 1))
            var e = (
                6
                * ((a - b) * (a - b) * (n + 1) - a * b * (n + 2))
                / (a * b * (n + 2) * (n + 3))
            )
            check_real_draws(
                BetaSampler(a, b),
                m,
                v,
                e,
                m,
                BetaDistribution(a, b).cdf(m),
                bounded=True,
            )


def test_paired_gamma_normalization() raises:
    var s = MT19937(17)
    var t = s.copy()
    var u = s.copy()
    for a in [Float64(0.125), 1, 5]:
        var law = BetaSampler(a, 2)
        var first = GammaSampler(a)
        var second = GammaSampler(2)
        for _ in range(2048):
            var (x, y) = law.sample_pair(s)
            assert_equal(x, law.sample(u))
            var g = first.sample(t)
            var h = second.sample(t)
            near(x, g / (g + h), rel=3e-12)
            near(y, h / (g + h), rel=3e-12)
            near(x + y, 1, rel=1e-15)
    assert_equal(s.next_word(), t.next_word())


def test_two_underflows_and_extreme_shapes() raises:
    var lo = nextafter(Float64(0), Float64(1))
    var hi = nextafter(inf[.float64](), Float64(0))
    var w = Words(0, 0, 0)
    assert_equal(BetaSampler(lo, lo).sample(w), 0.5)
    assert_equal(BetaSampler(hi, hi).sample(w), 0.5)
    var s = MT19937(19)
    var count = 0
    for _ in range(512):
        var x = BetaSampler(lo, lo).sample(s)
        assert_true(x == 0 or x == 1)
        count += Int(x == 1)
    assert_true(count > 160 and count < 352)
    var (major, minor) = BetaSampler(hi, 1).sample_pair(s)
    assert_equal(major, 1)
    assert_true(minor > 0)
    for x in [Float64(0), -1, nan[.float64](), inf[.float64]()]:
        with assert_raises[DistributionError]():
            _ = BetaSampler(x, 1)
        with assert_raises[DistributionError]():
            _ = BetaSampler(1, x)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
