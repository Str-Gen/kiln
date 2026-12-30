from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from std.math import nan, inf, nextafter
from datastructures import (
    NoncentralBetaSampler,
    NoncentralBetaDistribution,
    NoncentralFSampler,
    BetaSampler,
    PoissonSampler,
    MT19937,
    DistributionError,
)
from noncentral_draw_model import check_quantiles
from continuous_model import near
from draw_model import Words


def test_mixed_pairs_and_scalar_stream() raises:
    for alpha in [Float64(0.125), 1, 4, 33.25]:
        for shift in [Float64(0), 0.125, 3, 64, 2199023255552.0]:
            var sampler = NoncentralBetaSampler(alpha, 0.75, shift)
            var mix = PoissonSampler(0.5 * shift)
            var stream = MT19937(71)
            var replay = stream.copy()
            var scalar = stream.copy()
            for _ in range(512):
                var j = mix.sample(replay)
                var model = BetaSampler(alpha + Float64(j), 0.75)
                var (a, b) = model.sample_pair(replay)
                var (x, y) = sampler.sample_pair(stream)
                assert_equal(x, a)
                assert_equal(y, b)
                assert_equal(x, sampler.sample(scalar))
                near(x + y, 1, rel=5e-16)
            var word = stream.next_word()
            assert_equal(replay.next_word(), word)
            assert_equal(scalar.next_word(), word)


def test_same_component_f_ratio() raises:
    for alpha in [Float64(0.25), 1, 15]:
        for beta in [Float64(0.5), 1, 9.5]:
            var shares = NoncentralBetaSampler(alpha, beta, 7)
            var f = NoncentralFSampler(2 * alpha, 2 * beta, 7)
            var s = MT19937(19)
            var t = s.copy()
            for _ in range(1024):
                var (x, y) = shares.sample_pair(s)
                near((x / y) * (beta / alpha), f.sample(t), rel=5e-12)
            assert_equal(s.next_word(), t.next_word())


def test_quantiles() raises:
    for alpha in [Float64(0.5), 1.125, 7]:
        for shift in [Float64(1), 32]:
            check_quantiles(
                NoncentralBetaSampler(alpha, 3, shift),
                NoncentralBetaDistribution(alpha, 3, shift),
                low=0,
                high=1,
            )


def test_limits_and_small_complement() raises:
    var tiny = nextafter(Float64(0), Float64(1))
    var huge = nextafter(inf[.float64](), Float64(0))
    var w = Words(0, 0, 0)
    assert_equal(NoncentralBetaSampler(tiny, tiny, 0.5).sample(w), 0.5)
    var s = MT19937(11)
    var (x, y) = NoncentralBetaSampler(huge, 1, 7).sample_pair(s)
    assert_equal(x, 1)
    assert_true(y > 0)
    for v in [Float64(0), -1, nan[.float64](), inf[.float64]()]:
        with assert_raises(error=DistributionError.invalid_shape):
            _ = NoncentralBetaSampler(v, 1, -1)
        with assert_raises(error=DistributionError.invalid_shape):
            _ = NoncentralBetaSampler(1, v, -1)
    for v in [Float64(-1), nan[.float64](), inf[.float64](), 2199023255553.0]:
        with assert_raises(error=DistributionError.invalid_noncentrality):
            _ = NoncentralBetaSampler(1, 1, v)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
