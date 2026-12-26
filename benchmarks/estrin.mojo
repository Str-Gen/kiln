"""Single-point and batch Estrin timings. See docs/e-series/estrin.md."""

from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.math import isfinite
from std.sys import simd_width_of
from std.time import perf_counter_ns
from datastructures import (
    FloatPolynomialRing,
    estrin_evaluate,
    estrin_evaluate_many,
)


def _batch[
    n: Int, //, width: Int
](coefficients: Array[Float64, n], points: ImmSpan[Float64, _]) raises:
    var count = len(points)
    var repetitions = max(1, 16384 // count)
    for sample in range(-2, 7):
        var checksum = Float64(0)
        var start = perf_counter_ns()
        for _ in range(repetitions):
            var values = estrin_evaluate_many[width](coefficients, points)
            keep(values.unsafe_ptr())
            for y in values:
                checksum += y
        keep(checksum)
        var elapsed = perf_counter_ns() - start
        if not isfinite(checksum):
            raise Error("nonfinite batch checksum")
        if sample >= 0:
            print(
                n,
                "batch",
                width,
                count,
                sample,
                Float64(elapsed) / Float64(repetitions * count),
                checksum,
                sep=",",
            )


def _run[n: Int]() raises:
    var coefficients = Array[Float64, n](fill=0)
    for i in range(n):
        coefficients[i] = black_box(Float64((17 + i * 3) % 31 - 15) / 16)
    for sample in range(-2, 7):
        var checksum = Float64(0)
        var start = perf_counter_ns()
        for i in range(16384):
            var x = Float64(i % 129 - 64) / 64
            checksum += estrin_evaluate[FloatPolynomialRing](coefficients, x)
        keep(checksum)
        var elapsed = perf_counter_ns() - start
        if not isfinite(checksum):
            raise Error("nonfinite pointwise checksum")
        if sample >= 0:
            print(
                n,
                "point",
                1,
                1,
                sample,
                Float64(elapsed) / 16384,
                checksum,
                sep=",",
            )

    # Offset one scalar. Count 17 and 4099 exercise several tail lengths.
    var storage = List[Float64](capacity=4100)
    storage.append(0)
    for i in range(4099):
        storage.append(black_box(Float64(i % 129 - 64) / 64))
    for count in [1, 17, 4099]:
        var points = Span(storage)[1 : count + 1]
        comptime for width in [1, 2, 4, 8]:
            _batch[width](coefficients, points)
        comptime native = simd_width_of[Float64]()
        comptime if native > 8:
            _batch[native](coefficients, points)


def main() raises:
    print("coefficients,kernel,width,points,sample,ns,checksum")
    comptime for n in [1, 3, 16, 33, 128]:
        _run[n]()
