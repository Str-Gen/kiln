"""Time ordered and batched ingestion and merging precomputed summaries."""

from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.math import clamp
from std.sys import simd_width_of
from std.testing import assert_equal, assert_true
from std.time import perf_counter_ns
from datastructures import RunningStats
from timing import header, report


def _summarize[
    mode: Int, width: Int
](
    data: ImmSpan[Float64, _], parts: ImmSpan[RunningStats, _]
) raises -> RunningStats:
    var stats = RunningStats()
    comptime if mode == 0:
        for x in data:
            stats.update(x)
    elif mode == 1:
        stats.update_all[width](data)
    else:
        for part in parts:
            stats.merge(part)
    return stats^


@inline(.never)
def _run[
    mode: Int, width: Int
](data: ImmSpan[Float64, _], parts: ImmSpan[RunningStats, _]) raises -> Int:
    var stats = _summarize[mode, width](data, parts)
    keep(stats.mean())
    keep(stats.population_variance())
    return stats.count()


def _bench[
    mode: Int, width: Int = 1
](
    data: ImmSpan[Float64, _],
    parts: ImmSpan[RunningStats, _],
    workload: StringSpan,
    name: StringSpan,
) raises:
    var n = len(data)
    var iters = clamp(1048576 // n, 2, 32768)
    comptime if mode == 2:
        iters = clamp(16384 // len(parts), 2, 32768)
    # These two input families have exact dyadic translated sums and squares.
    var stats = _summarize[mode, width](data, parts)
    assert_equal(stats.count(), n)
    var total = Float64(0)
    var squares = Float64(0)
    var radius = Float64(0)
    for x in data:
        var d = x - data[0]
        total += d
        squares += d * d
        radius = max(radius, abs(d))
    var mean = total / Float64(n)
    var variance = squares / Float64(n) - mean * mean
    comptime eps = Float64(1) / Float64(1 << 52)
    var scale = 32 * Float64(n) * eps
    var absolute_mean = data[0] + mean
    assert_true(
        abs(stats.mean() - absolute_mean)
        <= 2 * eps * abs(absolute_mean) + scale * radius
    )
    assert_true(
        abs(stats.population_variance() - variance)
        <= scale * variance + (scale * radius) ** 2
    )
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for _ in range(iters):
            checksum += _run[mode, width](black_box(data), black_box(parts))
        var elapsed = perf_counter_ns() - start
        assert_equal(checksum, n * iters)
        report(workload, n, name, sample, iters, elapsed, checksum)


def main() raises:
    header()
    for n in [1, 7, 17, 257, 65539, 1048579]:
        for shifted in [False, True]:
            var state = UInt64(20261221)
            var data = List[Float64](capacity=n)
            for _ in range(n):
                state = state * 6364136223846793005 + 1442695040888963407
                var z = Float64(Int(state >> 56) - 128)
                data.append(1e12 + z / 4096 if shifted else z)
            var parts = List[RunningStats]()
            for i in range(0, n, 256):
                var stats = RunningStats()
                stats.update_all(Span(data)[i : min(i + 256, n)])
                parts.append(stats^)
            var label = "shifted" if shifted else "mixed"
            _bench[0](data, parts, label, "single")
            _bench[1](data, parts, label, "scalar")
            _bench[1, 2](data, parts, label, "w2")
            _bench[1, 4](data, parts, label, "w4")
            _bench[1, simd_width_of[Float64]()](data, parts, label, "native")
            _bench[2](data, parts, label, "merge")
