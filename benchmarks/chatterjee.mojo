"""Measure rank dependence at increasing neighborhood sizes."""

from std.benchmark import black_box
from datastructures import (
    StatisticsError,
    chatterjee_correlation,
    chatterjee_correlation_mnn,
)
from inference_timing import header, measure
from model_inputs import ordered_pairs, neighborhood


def run(n: Int, index: Int) raises:
    var (x, y) = ordered_pairs(n, index)
    for sample in range(-2, 7):
        for turn in range(4):
            comptime for j in range(4):
                if (turn + sample + 2) % 4 == j:
                    comptime w = 1 << j

                    def first() raises StatisticsError {
                        x, y
                    } -> Tuple[Float64, Float64]:
                        return chatterjee_correlation[w](
                            black_box(x), black_box(y)
                        ), Float64(0)

                    measure(n, index, 0, w, sample, first)
                    for mode in range(1, 6):
                        var m = neighborhood(n, mode)

                        def window() raises StatisticsError {
                            x, y, m
                        } -> Tuple[Float64, Float64]:
                            return chatterjee_correlation_mnn[w](
                                black_box(x), black_box(y), m
                            ), Float64(0)

                        measure(n, index, mode, w, sample, window)


def main() raises:
    header()
    for n in [7, 67, 1027, 16387]:
        for index in [1, 14]:
            run(n, index)
