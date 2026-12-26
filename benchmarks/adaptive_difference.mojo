"""Separate one centered level and adaptive work on a fixed grid of centers."""

from std.benchmark import black_box, keep
from std.math import sin
from std.time import perf_counter_ns
from datastructures import (
    adaptive_difference,
    adaptive_differences,
    DifferenceFunction,
)
from std.collections import ImmSpan


@fieldwise_init
struct Function(DifferenceFunction):
    var reciprocal: Bool

    def evaluate[
        width: Int
    ](self, x: SIMD[.float64, width]) -> SIMD[.float64, width]:
        if self.reciprocal:
            return SIMD[.float64, width](1) / (2 + x)
        return sin(x)


def _run[order: Int](mode: Int, sample: Int) raises:
    var f = Function(mode == 1)
    var budget = 160 if mode == 2 else order + 2
    var step = Float64(0.0625) if mode == 2 else Float64(0)
    comptime for width in [1, 2, 4, 8]:
        var checksum = Float64(0)
        var work = 0
        var start = perf_counter_ns()
        for i in range(4096):
            var x = Float64(i % 128 - 64) / 64
            var estimate = adaptive_difference[order, 0, width](
                f,
                black_box(x),
                step=step,
                max_evaluations=budget,
                abs_tol=1e-8,
                rel_tol=0,
            )
            keep(estimate)
            checksum += estimate.value
            work += estimate.evaluations
        keep(checksum)
        keep(work)
        var elapsed = perf_counter_ns() - start
        if sample >= 0:
            print(
                order,
                mode,
                width,
                sample,
                Float64(elapsed) / 4096,
                checksum,
                work,
                sep=",",
            )


def _many[order: Int](x: ImmSpan[Float64, _], mode: Int, sample: Int) raises:
    var f = Function(mode == 1)
    var budget = 160 if mode == 2 else order + 2
    var step = Float64(0.0625) if mode == 2 else Float64(0)
    comptime for width in [1, 2, 4, 8]:
        var checksum = Float64(0)
        var work = 0
        var start = perf_counter_ns()
        var out = adaptive_differences[order, 0, width](
            f,
            black_box(x),
            step=step,
            max_evaluations=budget,
            abs_tol=1e-8,
            rel_tol=0,
        )
        keep(out)
        for y in out:
            checksum += y.value
            work += y.evaluations
        keep(checksum)
        keep(work)
        var elapsed = perf_counter_ns() - start
        if sample >= 0:
            print(
                order,
                mode + 3,
                width,
                sample,
                Float64(elapsed) / Float64(len(x)),
                checksum,
                work,
                sep=",",
            )


def main() raises:
    print("n,mode,width,sample,ns,checksum,work")
    var points = List[Float64](capacity=4097)
    points.append(0)
    for i in range(4096):
        points.append(Float64(i % 128 - 64) / 64)
    comptime for p in [2, 4, 6, 8]:
        for mode in range(3):
            for sample in range(-2, 7):
                _run[p](mode, sample)
                _many[p](Span(points)[1:], mode, sample)
