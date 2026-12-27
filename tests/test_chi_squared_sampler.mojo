from std.testing import TestSuite, assert_equal, assert_raises
from std.math import nan, inf, nextafter, log, exp, sin, cos, sqrt
from datastructures import (
    ChiSquaredSampler,
    ChiSquaredDistribution,
    MT19937,
    DistributionError,
    GammaSampler,
)
from draw_model import Words
from real_draw_model import check_real_draws, normal_pair, midpoint
from continuous_model import near


def test_normal_square_sum() raises:
    for df in range(1, 9):
        var law = ChiSquaredSampler(Float64(df))
        var s = MT19937(723)
        var t = s.copy()
        for _ in range(1024):
            var model = Float64(0)
            for i in range(df // 2):
                # Any angle gives the same squared norm. Reconstruct
                # two coordinates independently of the reduced formula.
                var r = sqrt(-2 * log(midpoint(t)))
                var theta = Float64(i + 1) * 1.3
                var a = r * cos(theta)
                var b = r * sin(theta)
                model += a * a + b * b
            if df % 2:
                var a = normal_pair(t)[0]
                model += a * a
            near(law.sample(s), model, rel=1e-14)
        assert_equal(s.next_word(), t.next_word())


def test_real_degrees_and_log_values() raises:
    for df in [Float64(0.75), 1, 2, 7, 8, 8.5, 97, 512]:
        var law = ChiSquaredSampler(df)
        check_real_draws(
            law, df, 2 * df, 12 / df, df, ChiSquaredDistribution(df).cdf(df)
        )
        var a = MT19937(17)
        var b = a.copy()
        for _ in range(128):
            near(law.sample(a), exp(law.sample_log(b)), rel=3e-12)
    var s = MT19937()
    var t = s.copy()
    for _ in range(512):
        assert_equal(
            ChiSquaredSampler(22).sample(s), GammaSampler(11, 2).sample(t)
        )


def test_invalid_degrees() raises:
    for x in [
        Float64(0),
        -1,
        nan[.float64](),
        inf[.float64](),
        nextafter(Float64(0), Float64(1)),
    ]:
        with assert_raises[DistributionError]():
            _ = ChiSquaredSampler(x)


def test_open_midpoint_extremes() raises:
    for word in [UInt64(0), Words.max_word]:
        var source = Words(word, word, 0)
        var x = ChiSquaredSampler(8).sample(source)
        var u = (
            Float64(word & ((UInt64(1) << 52) - 1)) + 0.5
        ) / 4503599627370496
        near(x, -8 * log(u), rel=3e-12)
        assert_equal(source.calls, 4)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
