"""Measure normal fit statistics on sorted data."""

from std.benchmark import black_box
from datastructures import (
    StatisticsError,
    NormalDistribution,
    anderson_darling_normal,
)
from inference_inputs import observations
from inference_timing import header, measure


def run(n: Int, index: Int) raises:
    var x = observations(n, index, False)
    sort(x)
    var normal = NormalDistribution(0, 2)
    for sample in range(-2, 7):
        for turn in range(4):
            comptime for j in range(4):
                if (turn + sample + 2) % 4 == j:
                    comptime w = 1 << j

                    def fitted() raises StatisticsError {
                        x
                    } -> Tuple[Float64, Float64]:
                        return anderson_darling_normal[w](
                            black_box(x)
                        ), Float64(0)

                    def known() raises StatisticsError {
                        x, normal
                    } -> Tuple[Float64, Float64]:
                        return anderson_darling_normal[w](
                            black_box(x), normal
                        ), Float64(0)

                    measure(n, index, 0, w, sample, fitted)
                    measure(n, index, 1, w, sample, known)


def main() raises:
    header()
    for n in [7, 67, 1027, 16387]:
        for index in [1, 14]:
            run(n, index)
