"""Warm, time and consume tests on prebuilt samples."""

from std.benchmark import keep
from std.time import perf_counter_ns
from datastructures import StatisticsError


def header():
    print("n,input,mode,width,sample,reps,ns,checksum")


def measure(
    n: Int,
    index: Int,
    mode: Int,
    width: Int,
    sample: Int,
    run: Some[def() raises StatisticsError -> Tuple[Float64, Float64]],
) raises StatisticsError:
    var reps = max(2, 4096 // n)
    var checksum = Float64(0)
    var start = perf_counter_ns()
    for _ in range(reps):
        var (t, p) = run()
        keep(t)
        keep(p)
        checksum += abs(t) + t / 8 + p
    var elapsed = perf_counter_ns() - start
    keep(checksum)
    if sample >= 0:
        print(
            n,
            index,
            mode,
            width,
            sample,
            reps,
            Float64(elapsed) / Float64(reps),
            checksum,
            sep=",",
        )
