"""Warm, time and consume an entire batch of special function values."""

from std.benchmark import keep
from std.time import perf_counter_ns
from datastructures import SignedLogGamma, SpecialFunctionError


def points(xs: List[Float64]) -> Float64:
    keep(xs)
    var score = Float64(0)
    comptime for j in range(3):
        var i = 0 if j == 0 else len(xs) // 2 if j == 1 else len(xs) - 1
        score += abs(xs[i]) + 0.25 * xs[i]
    return score


def signed_points(xs: List[SignedLogGamma]) -> Float64:
    keep(xs)
    var score = Float64(0)
    comptime for j in range(3):
        var i = 0 if j == 0 else len(xs) // 2 if j == 1 else len(xs) - 1
        var y = xs[i].log_abs
        score += abs(y) + 0.25 * y + Float64(1 + xs[i].sign)
    return score


def header():
    print("n,input,mode,width,sample,reps,ns,checksum")


def measure(
    n: Int,
    index: Int,
    mode: Int,
    width: Int,
    sample: Int,
    run: Some[def() raises SpecialFunctionError -> Float64],
) raises SpecialFunctionError:
    var reps = max(2, 1024 // n)
    var checksum = Float64(0)
    var start = perf_counter_ns()
    for _ in range(reps):
        var value = run()
        keep(value)
        checksum += value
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
