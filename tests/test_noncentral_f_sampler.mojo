from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from std.math import inf, nan, nextafter, exp, isfinite
from datastructures import (
    NoncentralFSampler,
    NoncentralFDistribution,
    FisherFSampler,
    GammaSampler,
    PoissonSampler,
    MT19937,
    DistributionError,
)
from noncentral_draw_model import check_quantiles
from continuous_model import near
from draw_model import Words


def test_normalization_after_mixture() raises:
    for m in [Float64(0.75), 2, 9.5, 65]:
        for n in [Float64(1.5), 2, 12]:
            for shift in [Float64(0.5), 3, 32, 2199023255552.0]:
                var sampler = NoncentralFSampler(m, n, shift)
                var stream = MT19937(29)
                var replay = stream.copy()
                var logs = stream.copy()
                for _ in range(256):
                    var j = PoissonSampler(0.5 * shift).sample(replay)
                    var a = GammaSampler(m / 2 + Float64(j)).sample(replay)
                    var b = GammaSampler(n / 2).sample(replay)
                    var x = sampler.sample(stream)
                    near(x, (a / b) * (n / m), rel=5e-12)
                    near(exp(sampler.sample_log(logs)), x, rel=5e-12)
                var word = stream.next_word()
                assert_equal(replay.next_word(), word)
                assert_equal(logs.next_word(), word)


def test_central_stream() raises:
    var stream = MT19937(91)
    var replay = stream.copy()
    for df in [Float64(0.75), 2, 3.5, 16]:
        var sampler = NoncentralFSampler(df, 7)
        var central = FisherFSampler(df, 7)
        for _ in range(128):
            assert_equal(sampler.sample(stream), central.sample(replay))
            assert_equal(sampler.sample_log(stream), central.sample_log(replay))
    assert_equal(stream.next_word(), replay.next_word())


def test_quantiles() raises:
    for shift in [Float64(1), 32]:
        for df in [Float64(1), 2.5, 12]:
            var sampler = NoncentralFSampler(df, 7, shift)
            var law = NoncentralFDistribution(df, 7, shift)
            check_quantiles(sampler, law, low=0, high=inf[.float64]())


def test_invalid_parameters_and_extreme_draws() raises:
    var tiny = nextafter(Float64(0), Float64(1))
    for v in [tiny, Float64(-1), 0, inf[.float64](), nan[.float64]()]:
        with assert_raises(error=DistributionError.invalid_degrees):
            _ = NoncentralFSampler(v, 2, -1)
        with assert_raises(error=DistributionError.invalid_degrees):
            _ = NoncentralFSampler(1, v, -1)
    for v in [Float64(-1), 2199023255553.0, inf[.float64](), nan[.float64]()]:
        with assert_raises(error=DistributionError.invalid_noncentrality):
            _ = NoncentralFSampler(1, 2, v)
    var w = Words(0, 0, 0)
    var rare = NoncentralFSampler(3, 0.0001, 0.5)
    var z = rare.sample_log(w)
    assert_true(z > 710 and isfinite(z))
    var dest = Array[Float64, 3](fill=-7)
    with assert_raises(error=DistributionError.result_too_large):
        rare.sample_into(w, Span(dest))
    for v in dest:
        assert_equal(v, -7)
    assert_equal(NoncentralFSampler(2 * tiny, 2 * tiny, 0.5).sample(w), 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
