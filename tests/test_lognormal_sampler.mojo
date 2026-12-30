"""Normal transforms, exponent boundaries and deterministic consumption."""

from std.math import exp, inf, isfinite, log, nan, nextafter
from std.memory import bitcast
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    DistributionError as Failure,
    LognormalDistribution,
    LognormalSampler,
    MT19937,
)
from continuous_model import near
from real_draw_model import normal_pair, check_real_draws
from draw_model import Words


def test_parameters_are_in_log_space() raises:
    for mu in [Float64(-1), 0, 0.75]:
        for scale in [Float64(0.125), 1, 3]:
            var sampler = LognormalSampler(mu, scale)
            var law = LognormalDistribution(mu, scale)
            near(sampler.from_standard(0), exp(mu))
            near(law.cdf(sampler.from_standard(0)), 0.5)
            for i in range(-4096, 4097):
                var z = Float64(i) / 512
                var x = sampler.from_standard(z)
                assert_true(abs(log(x) - (mu + scale * z)) < 1e-14)
                near(x, exp(mu + scale * z), rel=5e-15)


def test_log_moments_and_median() raises:
    var mu = Float64(-0.5)
    var sigma = Float64(0.75)
    var factor = exp(sigma * sigma)
    var mean = exp(mu + 0.5 * sigma * sigma)
    var excess = factor**4 + 2 * factor**3 + 3 * factor**2 - 6
    check_real_draws(
        LognormalSampler(mu, sigma),
        mean,
        (factor - 1) * mean * mean,
        excess,
        exp(mu),
        0.5,
    )


def test_exponent_endpoints_and_cancellation() raises:
    var s = LognormalSampler()
    assert_equal(s.from_standard(-745), bitcast[.float64](UInt64(1)))
    assert_equal(s.from_standard(-746), 0)
    var bound = log(Float64.max_finite)
    assert_true(isfinite(s.from_standard(bound)))
    assert_true(s.from_standard(bound) > Float64.max_finite * 0.9999999999999)
    with assert_raises(error=Failure.result_too_large):
        _ = s.from_standard(nextafter(bound, inf[.float64]()))
    var huge = Float64.max_finite
    var c = LognormalSampler(-huge, huge)
    assert_equal(c.from_standard(1), 1)
    assert_equal(c.from_standard(-2), 0)
    with assert_raises(error=Failure.result_too_large):
        _ = c.from_standard(2)


def test_replay_one_or_both() raises:
    var s = LognormalSampler(0.5, 2)
    var first = MT19937(20261230)
    var pair = first.copy()
    var model = first.copy()
    for _ in range(4096):
        var x, y = normal_pair(model)
        var a, b = s.sample_pair(pair)
        assert_equal(s.sample(first), a)
        near(a, exp(0.5 + 2 * x), rel=1e-14)
        near(b, exp(0.5 + 2 * y), rel=1e-14)
    var word = model.next_word()
    assert_equal(first.next_word(), word)
    assert_equal(pair.next_word(), word)
    # A sine overflow must not discard a valid cosine in a single draw.
    var quarter = UInt64(1) << 51
    var words = Words(0, quarter, 0)
    var wide = LognormalSampler(0, 100)
    near(wide.sample(words), 1, rel=1e-12)
    with assert_raises(error=Failure.result_too_large):
        _ = wide.sample_pair(words)
    assert_equal(words.calls, 4)
    words = Words(0, 0, 0)
    var block = Array[Float64, 3](fill=-1)
    with assert_raises(error=Failure.result_too_large):
        wide.sample_into(words, Span(block))
    assert_equal(words.calls, 2)
    for x in block:
        assert_equal(x, -1)


def test_order_and_tails() raises:
    var s = LognormalSampler()
    var x: List[Float64] = [
        nan[.float64](),
        -Float64.max_finite,
        -746,
        -745,
        -711,
        701,
        709,
        709.75,
    ]
    for i in range(257):
        x.append(Float64(i - 128) / 16)
    x.append(nan[.float64]())
    comptime for w in [1, 2, 4, 8, simd_width_of[Float64]()]:
        for n in [0, 1, 3, 7, 8, 9, 16, 17, len(x) - 2]:
            var out = s.from_standards[w](x[1 : n + 1])
            assert_equal(len(out), n)
            for i in range(n):
                near(out[i], s.from_standard(x[i + 1]), rel=1e-14)
        var bad: List[Float64] = [1, 710, nan[.float64](), 710]
        with assert_raises(error=Failure.result_too_large):
            _ = s.from_standards[w](bad)
        with assert_raises(error=Failure.nonfinite_argument):
            _ = s.from_standards[w](bad[2:])


def test_invalid() raises:
    for x in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises(error=Failure.invalid_location):
            _ = LognormalSampler(x)
        with assert_raises(error=Failure.nonfinite_argument):
            _ = LognormalSampler().from_standard(x)
    for x in [Float64(-1), 0, nan[.float64](), inf[.float64]()]:
        with assert_raises(error=Failure.invalid_scale):
            _ = LognormalSampler(1, x)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
