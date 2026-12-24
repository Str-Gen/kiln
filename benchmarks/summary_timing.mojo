"""One-shot streaming measurements with floating output checksums."""

from std.benchmark import keep
from std.time import perf_counter_ns


def score[width: SIMDLength](v: SIMD[.float64, width]) -> SIMD[.float64, width]:
    return abs(v) + v / 8


def measure(
    n: Int, mode: Int, width: Int, reps: Int, run: Some[def() raises -> Float64]
) raises:
    for sample in range(-2, 7):
        var checksum = Float64(0)
        var start = perf_counter_ns()
        for _ in range(reps):
            checksum += run()
        var elapsed = perf_counter_ns() - start
        keep(checksum)
        if sample >= 0:
            print(
                mode,
                n,
                width,
                sample,
                reps,
                Float64(elapsed) / Float64(reps),
                checksum,
                sep=",",
            )
