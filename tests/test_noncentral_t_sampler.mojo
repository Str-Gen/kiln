from std.testing import TestSuite, assert_equal, assert_raises
from std.math import inf, nan, nextafter, sqrt
from datastructures import (
    NoncentralTSampler,
    NoncentralTDistribution,
    StudentsTSampler,
    NormalDistribution,
    ChiSquaredSampler,
    MT19937,
    DistributionError,
)
from noncentral_draw_model import check_quantiles
from continuous_model import near
from real_draw_model import normal_pair
from draw_model import frequency


def test_replay_signed_shifts() raises:
    for df in [Float64(0.125), 0.5, 1, 2, 7, 9.5, 101]:
        var chi = ChiSquaredSampler(df)
        for delta in [Float64(-4), 0, 0.5, 10]:
            var sampler = NoncentralTSampler(df, delta)
            var stream = MT19937(29)
            var replay = stream.copy()
            for _ in range(512):
                var z = normal_pair(replay)[0]
                var y = chi.sample(replay)
                var expected = (z + delta) / sqrt(y / df)
                near(sampler.from_standard(z, y), expected, rel=5e-12)
                near(sampler.sample(stream), expected, rel=5e-12)
            assert_equal(stream.next_word(), replay.next_word())


def test_central_stream_and_sign() raises:
    var stream = MT19937(99)
    var replay = stream.copy()
    for df in [Float64(0.125), 3, 10]:
        var central = StudentsTSampler(df)
        var sampler = NoncentralTSampler(df)
        for _ in range(512):
            assert_equal(sampler.sample(stream), central.sample(replay))
    assert_equal(stream.next_word(), replay.next_word())
    for delta in [Float64(-2), -0.5, 0.5, 2]:
        var alt = NoncentralTSampler(3, delta)
        var below = 0
        for _ in range(32768):
            below += Int(alt.sample(stream) <= 0)
        frequency(below, 32768, NormalDistribution().cdf(-delta))


def test_quantiles() raises:
    for df in [Float64(1.5), 7, 12]:
        for shift in [Float64(-1), 2]:
            check_quantiles(
                NoncentralTSampler(df, shift),
                NoncentralTDistribution(df, shift),
                low=-inf[.float64](),
                high=inf[.float64](),
            )


def test_lane_spans() raises:
    var z = Array[Float64, 71](fill=-7)
    var chi = Array[Float64, 73](fill=-1)
    var sampler = NoncentralTSampler(3, -1.5)
    for i in range(67):
        z[i + 1] = Float64(i - 28) / 4
        chi[i + 3] = Float64(i + 1) / 16
    chi[11] = nextafter(Float64(0), Float64(1))
    chi[27] = nextafter(inf[.float64](), Float64(0))
    comptime for w in [1, 2, 4, 8]:
        for n in range(68):
            var out = sampler.from_standards[w](
                Span(z)[1 : 1 + n], Span(chi)[3 : 3 + n]
            )
            assert_equal(len(out), n)
            for i in range(n):
                assert_equal(
                    out[i], sampler.from_standard(z[i + 1], chi[i + 3])
                )
    assert_equal(chi[0], -1)
    assert_equal(z[0], -7)


def test_errors_and_rescaled_numerators() raises:
    var hi = nextafter(inf[.float64](), Float64(0))
    var lo = nextafter(Float64(0), Float64(1))
    for v in [Float64(0), -1, lo, nan[.float64](), inf[.float64]()]:
        with assert_raises(error=DistributionError.invalid_degrees):
            _ = NoncentralTSampler(v, inf[.float64]())
    for v in [inf[.float64](), -inf[.float64](), nan[.float64]()]:
        with assert_raises(error=DistributionError.invalid_noncentrality):
            _ = NoncentralTSampler(1, v)
    var sampler = NoncentralTSampler(1, hi)
    assert_equal(sampler.from_standard(hi, 4), hi)
    assert_equal(NoncentralTSampler(1, -hi).from_standard(-hi, 4), -hi)
    var z = Array[Float64, 9](fill=hi)
    var chi = Array[Float64, 9](fill=4)
    for x in sampler.from_standards(z, chi):
        assert_equal(x, hi)
    chi[3] = 0
    z[4] = nan[.float64]()
    with assert_raises(error=DistributionError.length_mismatch):
        _ = sampler.from_standards(Span(z)[:8], chi)
    with assert_raises(error=DistributionError.invalid_scale):
        _ = sampler.from_standards[8](z, chi)
    chi[3] = 4
    with assert_raises(error=DistributionError.nonfinite_argument):
        _ = sampler.from_standards[8](z, chi)
    chi[2] = 1
    with assert_raises(error=DistributionError.result_too_large):
        _ = sampler.from_standards[8](z, chi)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
