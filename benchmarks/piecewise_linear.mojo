"""Complete draws from three densities on unequal intervals. See E031."""

from std.benchmark import black_box, keep
from std.math import isfinite
from std.time import perf_counter_ns
from datastructures import MT19937, PiecewiseLinearSampler


def main() raises:
    print("mode,sample,ns,checksum")
    var knots: Array[Float64, 4] = [0, 1, 2, 5]
    var cases: Array[Array[Float64, 4], 3] = [
        [2, 0, 0, 1],
        [1, 1, 1, 1],
        [0, 2, 0, 1],
    ]
    var means: Array[Float64, 3] = [38.0 / 15, 2.5, 16.0 / 7]
    for mode in range(3):
        var law = PiecewiseLinearSampler(Span(knots), Span(cases[mode]))
        for sample in range(-2, 7):
            var engine = MT19937(black_box(UInt32(20261223)))
            var checksum = Float64(0)
            var start = perf_counter_ns()
            for _ in range(65536):
                checksum += law.sample(engine)
            keep(checksum)
            var elapsed = perf_counter_ns() - start
            if (
                not isfinite(checksum)
                or abs(checksum / 65536 - means[mode]) > 0.04
            ):
                raise Error("sample mean outside tolerance")
            if sample >= 0:
                print(mode, sample, Float64(elapsed) / 65536, checksum, sep=",")
