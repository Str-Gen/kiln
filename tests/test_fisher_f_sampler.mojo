from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from std.math import nan, inf, nextafter, exp, isfinite
from datastructures import (
    FisherFSampler,
    FisherFDistribution,
    DistributionError,
    GammaSampler,
    MT19937,
)
from draw_model import Words
from real_draw_model import check_real_draws
from continuous_model import near


def test_f_moments() raises:
    for m in [Float64(0.5), 1, 10, 101]:
        for n in [Float64(24), 100]:
            var mean = n / (n - 2)
            var v = 2 * mean * mean * (m + n - 2) / (m * (n - 4))
            var e = (
                12
                * (m * (5 * n - 22) * (m + n - 2) + (n - 4) * (n - 2) * (n - 2))
                / (m * (n - 6) * (n - 8) * (m + n - 2))
            )
            check_real_draws(
                FisherFSampler(m, n),
                mean,
                v,
                e,
                mean,
                FisherFDistribution(m, n).cdf(mean),
            )


def test_stream_ratio_and_log() raises:
    for m in [Float64(0.75), 2, 8, 20.5]:
        var s = MT19937(13)
        var t = s.copy()
        var u = s.copy()
        var sampler = FisherFSampler(m, 10)
        for _ in range(1024):
            var x = GammaSampler(m / 2).sample(t)
            var y = GammaSampler(5).sample(t)
            var got = sampler.sample(s)
            near(got, (x * 10) / (y * m), rel=3e-12)
            near(exp(sampler.sample_log(u)), got, rel=3e-12)
        assert_equal(s.next_word(), t.next_word())


def test_extreme_degrees_and_endpoints() raises:
    var tiny = nextafter(Float64(0), Float64(1))
    var huge = nextafter(inf[.float64](), Float64(0))
    var w = Words(0, 0, 0)
    assert_equal(FisherFSampler(2 * tiny, 2 * tiny).sample(w), 1)
    assert_equal(FisherFSampler(huge, huge).sample(w), 1)
    var rare = FisherFSampler(3, 0.0001)
    var log_x = rare.sample_log(w)
    assert_true(log_x > 710 and isfinite(log_x))
    with assert_raises[DistributionError]():
        _ = rare.sample(w)
    assert_equal(FisherFSampler(0.0001, 3).sample(w), 0)
    for x in [tiny, 0, -1, nan[.float64](), inf[.float64]()]:
        with assert_raises[DistributionError]():
            _ = FisherFSampler(x, 5)
        with assert_raises[DistributionError]():
            _ = FisherFSampler(5, x)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
