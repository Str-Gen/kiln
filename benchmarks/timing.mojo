"""Shared one-thread benchmark reporting. See docs/algorithm-benchmarks.md."""

from std.benchmark import keep
from std.time import perf_counter_ns


def header():
    print("workload,n,variant,sample,iterations,ns,checksum")


def report(
    workload: StringSpan,
    n: Int,
    variant: StringSpan,
    sample: Int,
    iterations: Int,
    elapsed: Int,
    checksum: Int,
):
    keep(checksum)
    if sample >= 0:
        print(
            workload,
            n,
            variant,
            sample,
            iterations,
            Float64(elapsed) / Float64(iterations),
            checksum,
            sep=",",
        )


def measure(
    workload: StringSpan,
    n: Int,
    variant: StringSpan,
    iterations: Int,
    operation: Some[def(Int) -> Int],
):
    """Time a non-raising operation on reused inputs, including result disposal.
    """
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(iterations):
            checksum += operation(i)
        var elapsed = perf_counter_ns() - start
        report(workload, n, variant, sample, iterations, elapsed, checksum)
