from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from std.collections import Span
from datastructures import PiecewiseConstantSampler, MT19937


def main() raises:
    print("mode,sample,ns,checksum")
    var knots: Array[Float64, 4] = [0, 1, 2, 5]
    for mode in range(3):
        var weights: Array[Float64, 3] = (
            [2.0, 0.0, 1.0] if mode
            == 0 else [1.0, 1.0, 1.0] if mode
            == 1 else [0.0, 2.0, 0.0]
        )
        var law = PiecewiseConstantSampler(Span(knots), Span(weights))
        for sample in range(-2, 7):
            var engine = MT19937(black_box(UInt32(20261223)))
            var checksum = Float64(0)
            var start = perf_counter_ns()
            for _ in range(65536):
                checksum += law.sample(engine)
            var elapsed = perf_counter_ns() - start
            keep(checksum)
            if sample >= 0:
                print(mode, sample, Float64(elapsed) / 65536, checksum, sep=",")
