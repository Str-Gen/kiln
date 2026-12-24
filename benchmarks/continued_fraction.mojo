"""Evaluate both orientations at fixed finite truncations."""

from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import (
    continued_fraction_a,
    continued_fraction_b,
    SeriesResult,
)


def _evaluate[
    width: Int
](seed: Int, terms: Int, mode: Int) raises -> SeriesResult:
    def pair(i: Int) {imm seed} -> Tuple[Float64, Float64]:
        return (
            1 + Float64((seed + 17 * i) % 251) / 512,
            1 + Float64((11 * seed + 23 * i) % 127) / 256,
        )

    if mode:
        return continued_fraction_a[width](pair, terms, relative=0)
    return continued_fraction_b[width](pair, terms, relative=0)


def main() raises:
    print("size,mode,width,sample,ns,checksum,terms")
    for n in [2, 7, 12, 18]:
        for mode in range(2):
            for sample in range(-2, 7):
                comptime for width in [1, 2]:
                    var checksum = Float64(0)
                    var terms = 0
                    var start = perf_counter_ns()
                    for i in range(4096):
                        var result = _evaluate[width](black_box(i), n, mode)
                        checksum += result.value
                        terms += result.terms
                    keep(checksum)
                    keep(terms)
                    var elapsed = perf_counter_ns() - start
                    if sample >= 0:
                        print(
                            n,
                            mode,
                            width,
                            sample,
                            Float64(elapsed) / 4096,
                            checksum,
                            terms,
                            sep=",",
                        )
