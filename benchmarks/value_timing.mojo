"""Warm, time and consume exact integer workloads."""

from std.benchmark import keep
from std.time import perf_counter_ns


def header():
    print("mode,n,width,sample,reps,ns,checksum")


def measure(
    mode: Int,
    n: Int,
    width: Int,
    sample: Int,
    run: Some[def() raises -> UInt64],
    *,
    repetitions: Int = 0,
) raises:
    var reps = repetitions if repetitions > 0 else max(2, 16384 // n)
    var checksum = UInt64(0)
    var start = perf_counter_ns()
    for _ in range(reps):
        var value = run()
        keep(value)
        checksum += value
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
