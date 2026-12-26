"""Separate filter setup from applying a stored fit to unaligned data."""

from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.time import perf_counter_ns
from datastructures import (
    LanczosDerivative,
    SeriesAccumulator,
    PlainSeries,
    CompensatedSeries,
)


def _build[order: Int](r: Int, p: Int, sample: Int) raises:
    var reps = max(8, 512 // r)
    var sum = 0
    var start = perf_counter_ns()
    for _ in range(reps):
        var d = LanczosDerivative[order](0.125, black_box(r), p)
        keep(d)
        sum += len(d)
    keep(sum)
    var elapsed = perf_counter_ns() - start
    if sample >= 0:
        print(
            0,
            1000 * order + 100 * p + r,
            1,
            sample,
            Float64(elapsed) / Float64(reps),
            sum,
            reps,
            sep=",",
        )


def _run[
    order: Int, //, P: SeriesAccumulator
](
    filter: LanczosDerivative[order],
    a: ImmSpan[Float64, _],
    mode: Int,
    sample: Int,
) raises:
    var n = len(a)
    var reps = max(2, 8192 // n)
    comptime for width in [1, 2, 4, 8]:
        var checksum = Float64(0)
        var start = perf_counter_ns()
        for _ in range(reps):
            var y = filter.apply[width, P](black_box(a))
            keep(y)
            for s in y:
                checksum += s * s
        keep(checksum)
        var elapsed = perf_counter_ns() - start
        if sample >= 0:
            print(
                n,
                mode,
                width,
                sample,
                Float64(elapsed) / Float64(reps * n),
                checksum,
                reps * n,
                sep=",",
            )


def main() raises:
    print("n,mode,width,sample,ns,checksum,work")
    comptime for order in [1, 2]:
        for r in [3, 9, 18, 40]:
            for p in [3, 5]:
                var mode = order * 1000 + p * 100 + r
                for sample in range(-2, 7):
                    _build[order](r, p, sample)
                var filter = LanczosDerivative[order](0.125, r, p)
                for n in [2 * r + 1, 4099]:
                    var input = List[Float64](length=3, fill=0)
                    var seed = UInt64(20261224 + n)
                    for i in range(n):
                        seed = seed * 6364136223846793005 + 1442695040888963407
                        input.append(
                            Float64(i - n // 2) / Float64(n)
                            + Float64(seed >> 40) / 16777216.0
                            - 0.5
                        )
                    var data = Span(input)[3:]
                    for sample in range(-2, 7):
                        _run[PlainSeries](filter, data, mode, sample)
                        _run[CompensatedSeries](
                            filter, data, 10000 + mode, sample
                        )
