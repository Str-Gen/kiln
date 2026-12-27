from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import nan, inf, nextafter, log, exp, isfinite
from datastructures import (
    GammaSampler,
    GammaDistribution,
    MT19937,
    DistributionError,
)
from draw_model import Words
from real_draw_model import check_real_draws, midpoint
from continuous_model import near


def test_unit_shape_and_scale() raises:
    var a = MT19937(20261227)
    var b = a.copy()
    var sampler = GammaSampler(1, 5)
    for _ in range(4096):
        assert_equal(sampler.sample(a), -5 * log(midpoint(b)))
    assert_equal(a.next_word(), b.next_word())
    for shape in [Float64(0.125), 0.9, 1, 1.001, 7, 5000]:
        var scaled = GammaSampler(shape, 2)
        var cut = shape * 2
        check_real_draws(
            scaled,
            cut,
            shape * 4,
            6 / shape,
            cut,
            GammaDistribution(shape, 2).cdf(cut),
        )


def test_boosted_shape_and_log_draws() raises:
    for shape in [Float64(0.25), 0.5, 0.75]:
        var small = GammaSampler(shape, 3)
        var large = GammaSampler(shape + 1)
        var a = MT19937(93)
        var b = a.copy()
        var c = a.copy()
        for _ in range(1024):
            var x = small.sample(a)
            var want = 3 * large.sample(b) * midpoint(b) ** (1 / shape)
            near(x, want, rel=3e-12)
            near(x, exp(small.sample_log(c)), rel=3e-12)
        assert_equal(a.next_word(), b.next_word())


def test_range_and_rejection() raises:
    var hi = nextafter(inf[.float64](), Float64(0))
    var lo = nextafter(Float64(0), Float64(1))
    var a = MT19937(87)
    var huge = GammaSampler(hi, 2)
    assert_true(isfinite(huge.sample_log(a)))
    with assert_raises[DistributionError]():
        _ = huge.sample(a)
    assert_equal(GammaSampler(lo).sample(a), 0)
    assert_equal(GammaSampler(lo).sample_log(a), -inf[.float64]())
    var bad = Words(0, UInt64(1) << 52, 0)
    with assert_raises[DistributionError]():
        _ = GammaSampler(1.01).sample(bad)
    assert_equal(bad.calls, 512)
    for x in [Float64(0), -1, nan[.float64](), inf[.float64]()]:
        with assert_raises[DistributionError]():
            _ = GammaSampler(x)
        with assert_raises[DistributionError]():
            _ = GammaSampler(2, x)


def test_scale_recovers_underflow() raises:
    var w = Words(0, 0, 0)
    var a = GammaSampler(0.04)
    var b = GammaSampler(0.04, 1e280)
    assert_equal(a.sample(w), 0)
    var x = b.sample(w)
    assert_true(x > 0)
    near(x, exp(a.sample_log(w) + log(Float64(1e280))), rel=3e-12)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
