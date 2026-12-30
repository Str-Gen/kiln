"""Open midpoint inversion, independent signed magnitudes and draw order."""

from std.math import exp, inf, isfinite, log, nan, nextafter
from std.memory import bitcast
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    DistributionError as Failure,
    LaplaceDistribution,
    LaplaceSampler,
    MT19937,
    RandomWordEngine,
)
from draw_model import Words
from real_draw_model import check_real_draws, midpoint
from continuous_model import near


def test_inverse_and_reflection() raises:
    var standard = LaplaceSampler()
    for location in [Float64(-2), 0, 3]:
        for scale in [Float64(0.25), 1, 4]:
            var sampler = LaplaceSampler(location, scale)
            var law = LaplaceDistribution(location, scale)
            for i in range(1, 4096):
                var u = Float64(i) / 4096
                var x = sampler.from_unit(u)
                near(law.cdf(x), u, rel=1e-13)
                assert_equal(standard.from_unit(u), -standard.from_unit(1 - u))
                var magnitude = -log(2 * min(u, 1 - u))
                near(sampler.from_exponential(magnitude, u < 0.5), x)
            assert_equal(sampler.from_unit(0.5), location)
            assert_equal(sampler.from_exponential(0, True), location)


def test_open_extremes_and_overflow() raises:
    var sampler = LaplaceSampler()
    var tiny = bitcast[.float64](UInt64(1))
    var last = nextafter(Float64(1), 0)
    near(sampler.from_unit(tiny), -1073 * log(Float64(2)), rel=1e-14)
    near(sampler.from_unit(last), 52 * log(Float64(2)), rel=1e-14)
    var big = Float64.max_finite
    var s = LaplaceSampler(-big, big)
    assert_equal(s.from_exponential(1.5, False), big * 0.5)
    assert_true(isfinite(s.from_unit(1 - exp(Float64(-1.5)) / 2)))
    with assert_raises(error=Failure.result_too_large):
        _ = s.from_unit(last)
    with assert_raises(error=Failure.result_too_large):
        _ = s.from_exponential(3, True)


def test_fixed_seed_draws() raises:
    var sampler = LaplaceSampler(3, 2)
    check_real_draws(sampler, 3, 8, 3, 3, 0.5, positive=False)
    var a = MT19937(253)
    var b = a.copy()
    for _ in range(4096):
        assert_equal(sampler.sample(a), sampler.from_unit(midpoint(b)))
    assert_equal(a.next_word(), b.next_word())
    var w = Words(0, Words.max_word, 0)
    var lo = sampler.sample(w)
    var hi = sampler.sample(w)
    assert_true(isfinite(lo) and lo < 3 and isfinite(hi) and hi > 3)
    assert_equal(w.calls, 2)


@fieldwise_init
struct Five(RandomWordEngine):
    comptime min_word = UInt64(7)
    comptime max_word = UInt64(11)
    var calls: Int

    def next_word(mut self) -> UInt64:
        self.calls += 1
        return 11 if self.calls == 1 else 7


def test_rejection_and_partial_failure() raises:
    var s = LaplaceSampler()
    var f = Five(0)
    var w = Words(0, 0, 0)
    assert_equal(s.sample(f), s.sample(w))
    # The five-word range uses two one-bit and 25 two-bit chunks,
    # plus the first rejected out-of-range word.
    assert_equal(f.calls, 28)
    var huge = LaplaceSampler(0, Float64.max_finite)
    var words = Words(UInt64(1) << 51, 0, 0)
    var out = Array[Float64, 4](fill=-7)
    with assert_raises(error=Failure.result_too_large):
        huge.sample_into(words, Span(out)[1:])
    assert_equal(words.calls, 2)
    assert_true(out[1] > 0)
    for i in [0, 2, 3]:
        assert_equal(out[i], -7)


def test_unit_lanes() raises:
    var x: List[Float64] = [nan[.float64]()]
    for i in range(257):
        x.append((Float64(i) + 0.5) / 257)
    x.append(1)
    var s = LaplaceSampler(-1, 4)
    for n in [0, 1, 2, 3, 7, 8, 9, 15, 16, 17, 257]:
        comptime for w in [1, 2, 4, 8, simd_width_of[Float64]()]:
            var y = s.from_units[w](x[1 : n + 1])
            assert_equal(len(y), n)
            for i in range(n):
                assert_true(abs(y[i] - s.from_unit(x[i + 1])) <= 2e-14)
    for i in range(9):
        var u = List[Float64](length=11, fill=0.5)
        u[i] = 0.001
        u[i + 1] = 0
        with assert_raises(error=Failure.result_too_large):
            _ = LaplaceSampler(0, Float64.max_finite).from_units[8](u)
        u[i] = 1
        u[i + 1] = 0.001
        with assert_raises(error=Failure.invalid_probability):
            _ = LaplaceSampler(0, Float64.max_finite).from_units[8](u)


def test_domains() raises:
    var s = LaplaceSampler()
    for x in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises(error=Failure.invalid_location):
            _ = LaplaceSampler(x)
        with assert_raises(error=Failure.nonfinite_argument):
            _ = s.from_exponential(x, False)
    with assert_raises(error=Failure.invalid_probability):
        _ = s.from_unit(1)
    with assert_raises(error=Failure.invalid_shape):
        _ = s.from_exponential(-1, False)
    for x in [Float64(0), -1, nan[.float64](), inf[.float64]()]:
        with assert_raises(error=Failure.invalid_scale):
            _ = LaplaceSampler(0, x)
        with assert_raises(error=Failure.invalid_probability):
            _ = s.from_unit(x)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
