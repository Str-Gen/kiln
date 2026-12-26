"""Forward differentiation over unaligned points with an owned output."""

from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.time import perf_counter_ns
from datastructures import (
    TaylorJet,
    JetFunction,
    DifferentiationError,
    jet_derivatives,
)


struct ExpSin(JetFunction):
    @staticmethod
    def evaluate[
        order: Int, width: Int
    ](x: TaylorJet[order, width]) raises DifferentiationError -> TaylorJet[
        order, width
    ]:
        var s, _ = x.sincos()
        return x.exp() * s


struct Rational(JetFunction):
    @staticmethod
    def evaluate[
        order: Int, width: Int
    ](x: TaylorJet[order, width]) raises DifferentiationError -> TaylorJet[
        order, width
    ]:
        var three = TaylorJet[order, width](SIMD[.float64, width](3))
        return (x * x + x) / (x + three)


def _run[
    order: Int, F: JetFunction
](data: ImmSpan[Float64, _], mode: Int, sample: Int) raises:
    var n = len(data)
    var reps = max(2, 8192 // n)
    comptime for width in [1, 2, 4, 8]:
        var checksum = Float64(0)
        var start = perf_counter_ns()
        for _ in range(reps):
            var out = jet_derivatives[order, width, F](black_box(data))
            keep(out)
            for x in out:
                checksum += x
        keep(checksum)
        var elapsed = perf_counter_ns() - start
        if sample >= 0:
            print(
                n,
                10 * order + mode,
                width,
                sample,
                Float64(elapsed) / Float64(reps * n),
                checksum,
                reps * n,
                sep=",",
            )


def main() raises:
    print("n,mode,width,sample,ns,checksum,work")
    for n in [7, 257, 4099]:
        var data = List[Float64](capacity=n + 1)
        data.append(0)
        for i in range(n):
            data.append(Float64(i % 127 - 63) / 64)
        var points = Span(data)[1:]
        comptime for order in [1, 3, 6, 10]:
            for sample in range(-2, 7):
                _run[order, ExpSin](points, 0, sample)
                _run[order, Rational](points, 1, sample)
