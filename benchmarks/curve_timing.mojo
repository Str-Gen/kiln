"""Setup and per-query timings for vector and uniform-sample interpolators."""
from std.benchmark import keep
from std.collections import Array
from std.time import perf_counter_ns
from datastructures import InterpolationError


def measure(
    n: Int,
    mode: Int,
    width: Int,
    sample: Int,
    reps: Int,
    operation: Some[def() raises InterpolationError -> Float64],
) raises InterpolationError:
    var checksum = Float64(0)
    var start = perf_counter_ns()
    for _ in range(reps):
        var result = operation()
        keep(result)
        checksum += result
    keep(checksum)
    var elapsed = perf_counter_ns() - start
    if sample >= 0:
        var work = reps * (257 if mode else 1)
        print(
            n,
            mode,
            width,
            sample,
            Float64(elapsed) / Float64(work),
            checksum,
            work,
            sep=",",
        )


def score(x: Float64) -> Float64:
    return abs(x) + x / 8


def score(p: Array[Float64, 3]) -> Float64:
    return score(p[0]) + score(p[1]) + score(p[2])


def total(points: List[Array[Float64, 3]]) -> Float64:
    keep(points)
    var acc = Float64(0)
    for p in points:
        acc += score(p)
    return acc


def total(values: List[Float64]) -> Float64:
    keep(values)
    var acc = Float64(0)
    for y in values:
        acc += score(y)
    return acc


def signal_queries(n: Int) -> List[Float64]:
    var times = List[Float64](capacity=257)
    for i in range(257):
        var j = (73 * i) % 257
        times.append(-3.5 + 0.25 * (Float64(n * (j - 96)) / 128 + 0.125))
    return times^
