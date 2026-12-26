"""Consume every coefficient, numerator and denominator of positive dyadics."""

from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import simple_convergents


def main() raises:
    print("size,mode,width,sample,ns,checksum,terms")
    for d in [1, 8, 64, 256]:
        for sample in range(-2, 7):
            comptime for width in [1, 2]:
                var checksum = Int64(0)
                var terms = 0
                var start = perf_counter_ns()
                for i in range(4096):
                    var history = simple_convergents[width](
                        Int64(black_box(i) + d), Int64(d), 128
                    )
                    for x in history:
                        checksum += (
                            x.numerator + 3 * x.denominator + 5 * x.coefficient
                        )
                    terms += len(history)
                keep(checksum)
                keep(terms)
                var elapsed = perf_counter_ns() - start
                if sample >= 0:
                    print(
                        d,
                        0,
                        width,
                        sample,
                        Float64(elapsed) / 4096,
                        checksum,
                        terms,
                        sep=",",
                    )
