"""Check empirical quantiles and ordered stream effects on an offset span."""
from std.testing import assert_equal, assert_true
from std.math import isfinite
from std.collections import MutSpan
from datastructures import MT19937, RandomSampler, ContinuousDistribution
from draw_model import frequency


def check_quantiles[
    S: RandomSampler, D: ContinuousDistribution
](sampler: S, law: D, *, low: Float64, high: Float64) raises where (
    S.Output == Float64
):
    var stream = MT19937(20261230)
    var replay = stream.copy()
    var block = Array[Float64, 69](fill=-7)
    var target = rebind[MutSpan[S.Output, origin_of(block)]](Span(block))
    sampler.sample_into(stream, target[:0])
    sampler.sample_into(stream, target[1:68])
    assert_equal(block[0], -7)
    assert_equal(block[68], -7)
    for i in range(1, 68):
        assert_equal(block[i], rebind[Float64](sampler.sample(replay)))
    assert_equal(stream.next_word(), replay.next_word())
    var cuts: Array[Float64, 3] = [
        law.quantile(0.1),
        law.quantile(0.5),
        law.quantile(0.9),
    ]
    var observed = Array[Int, 3](fill=0)
    comptime n = 32768
    for _ in range(n):
        var x = rebind[Float64](sampler.sample(stream))
        assert_true(isfinite(x) and low <= x <= high)
        comptime for j in range(3):
            observed[j] += Int(x <= cuts[j])
    comptime for j in range(3):
        frequency(observed[j], n, 0.1 + 0.4 * Float64(j))
