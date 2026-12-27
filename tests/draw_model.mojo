"""Independent moment checks and adversarial random words."""
from std.collections import MutSpan
from std.testing import assert_equal, assert_true
from std.math import sqrt
from datastructures import MT19937, RandomWordEngine, RandomSampler


@fieldwise_init
struct Words(ImplicitlyCopyable, RandomWordEngine):
    comptime min_word = UInt64(0)
    comptime max_word = (UInt64(1) << 53) - 1
    var first: UInt64
    var second: UInt64
    var calls: Int

    def next_word(mut self) -> UInt64:
        self.calls += 1
        return self.first if (self.calls % 2) else self.second


def frequency(k: Int, n: Int, p: Float64) raises:
    var count = Float64(n) * p
    assert_true(abs(Float64(k) - count) <= 7 * sqrt(count * (1 - p)) + 5)


def verify_draws[
    S: RandomSampler
](
    sampler: S,
    mean: Float64,
    variance: Float64,
    excess: Float64,
    cut: Int,
    cdf: Float64,
    upper: Int = Int.max,
) raises where (S.Output == Int):
    var stream = MT19937(20261227)
    var other = stream.copy()
    var block = Array[Int, 69](fill=-1)
    sampler.sample_into(
        stream, rebind[MutSpan[S.Output, origin_of(block)]](Span(block)[:0])
    )
    sampler.sample_into(
        stream, rebind[MutSpan[S.Output, origin_of(block)]](Span(block)[1:68])
    )
    assert_equal(block[0], -1)
    assert_equal(block[68], -1)
    for i in range(1, 68):
        assert_equal(block[i], rebind[Int](sampler.sample(other)))
    assert_equal(stream.next_word(), other.next_word())
    comptime n = 32768
    var first = Float64(0)
    var second = Float64(0)
    var below = 0
    for _ in range(n):
        var x = rebind[Int](sampler.sample(stream))
        assert_true(0 <= x <= upper)
        below += Int(x <= cut)
        var diff = Float64(x) - mean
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
