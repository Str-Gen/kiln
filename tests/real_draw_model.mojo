"""Independent moments, threshold checks and stream replay for real draws."""
from std.testing import assert_equal, assert_true
from std.math import abs, isfinite, sqrt, log, cos, sin, tau
from std.collections import MutSpan
from datastructures import RandomSampler, MT19937, random_bits
from draw_model import frequency


def midpoint(mut stream: MT19937) -> Float64:
    return (Float64(random_bits[52](stream)) + 0.5) / 4503599627370496


def normal_pair(mut stream: MT19937) -> Tuple[Float64, Float64]:
    var radius = sqrt(-2 * log(midpoint(stream)))
    var theta = tau * (Float64(random_bits[53](stream)) / 9007199254740992)
    return radius * cos(theta), radius * sin(theta)


def check_real_draws[
    S: RandomSampler
](
    sampler: S,
    mean: Float64,
    variance: Float64,
    excess: Float64,
    cut: Float64,
    cdf: Float64,
    *,
    positive: Bool = True,
    bounded: Bool = False,
) raises where (S.Output == Float64):
    var stream = MT19937(20261227)
    var other = stream.copy()
    var block = Array[Float64, 71](fill=-1)
    var span = rebind[MutSpan[S.Output, origin_of(block)]](Span(block))
    sampler.sample_into(stream, span[:0])
    sampler.sample_into(stream, span[1:70])
    assert_equal(block[0], -1)
    assert_equal(block[70], -1)
    for i in range(1, 70):
        assert_equal(block[i], rebind[Float64](sampler.sample(other)))
    assert_equal(stream.next_word(), other.next_word())
    comptime n = 32768
    var first = Float64(0)
    var second = Float64(0)
    var below = 0
    for _ in range(n):
        var x = rebind[Float64](sampler.sample(stream))
        assert_true(isfinite(x))
        if positive:
            assert_true(x >= 0)
        if bounded:
            assert_true(x <= 1)
        below += Int(x <= cut)
        var diff = x - mean
        first += diff
        second += diff * diff
    frequency(below, n, cdf)
    assert_true(
        abs(first / n) <= 7 * sqrt(variance / n) + 1e-10 * max(1.0, abs(mean))
    )
    assert_true(
        abs(second / n - variance)
        <= 9 * sqrt((excess + 2) / n) * variance + 1e-10 * max(1.0, variance)
    )
