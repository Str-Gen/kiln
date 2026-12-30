from std.testing import TestSuite, assert_equal, assert_raises
from std.math import nextafter, inf, nan, exp
from datastructures import (
    NoncentralChiSquaredSampler,
    NoncentralChiSquaredDistribution,
    PoissonSampler,
    ChiSquaredSampler,
    MT19937,
    DistributionError,
)
from noncentral_draw_model import check_quantiles
from real_draw_model import check_real_draws
from continuous_model import near


def test_ordered_poisson_and_log_streams() raises:
    for df in [Float64(0.125), 1, 2, 4, 8, 8.5, 65]:
        for shift in [Float64(0), 0.75, 4, 20, 200, 2199023255552.0]:
            var sampler = NoncentralChiSquaredSampler(df, shift)
            var mix = PoissonSampler(shift * 0.5)
            var engine = MT19937(17)
            var replay = engine.copy()
            var logs = engine.copy()
            for _ in range(256):
                var j = mix.sample(replay)
                var x = ChiSquaredSampler(df + 2 * Float64(j)).sample(replay)
                assert_equal(sampler.sample(engine), x)
                near(exp(sampler.sample_log(logs)), x, rel=3e-12)
            var word = engine.next_word()
            assert_equal(replay.next_word(), word)
            assert_equal(logs.next_word(), word)


def test_central_limit() raises:
    var stream = MT19937(31)
    var replay = stream.copy()
    for shift in [Float64(-0.0), nextafter(Float64(0), Float64(1))]:
        for df in [Float64(1), 2, 3.5, 16]:
            var central = ChiSquaredSampler(df)
            var sampler = NoncentralChiSquaredSampler(df, shift)
            for _ in range(256):
                assert_equal(sampler.sample(stream), central.sample(replay))
                assert_equal(
                    sampler.sample_log(stream), central.sample_log(replay)
                )
    assert_equal(stream.next_word(), replay.next_word())


def test_moments_and_quantiles() raises:
    for df in [Float64(0.75), 2, 8, 30]:
        for shift in [Float64(1), 22]:
            var sampler = NoncentralChiSquaredSampler(df, shift)
            var law = NoncentralChiSquaredDistribution(df, shift)
            var x = df + shift
            var v = df + 2 * shift
            check_real_draws(
                sampler,
                x,
                2 * v,
                12 * (df + 4 * shift) / (v * v),
                x,
                law.cdf(x),
            )
            check_quantiles(sampler, law, low=0, high=inf[.float64]())


def test_degree_and_noncentrality_checks() raises:
    for x in [
        Float64(0),
        -1,
        nextafter(Float64(0), Float64(1)),
        inf[.float64](),
        nan[.float64](),
    ]:
        with assert_raises(error=DistributionError.invalid_degrees):
            _ = NoncentralChiSquaredSampler(x, -1)
    for x in [
        Float64(-1),
        nextafter(Float64(0), Float64(-1)),
        2199023255553.0,
        inf[.float64](),
        nan[.float64](),
    ]:
        with assert_raises(error=DistributionError.invalid_noncentrality):
            _ = NoncentralChiSquaredSampler(1.0, x)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
