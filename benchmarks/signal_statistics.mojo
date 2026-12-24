"""Measure power ratios and peak-to-RMS."""

from std.benchmark import black_box
from datastructures import StatisticsError, oracle_snr, crest_factor
from inference_inputs import observations
from inference_timing import header, measure
from model_inputs import response


def run(n: Int, index: Int) raises:
    var x = observations(n, index, False)
    var y = response(n, index, 4, x)
    for sample in range(-2, 7):
        for turn in range(4):
            comptime for j in range(4):
                if (turn + sample + 2) % 4 == j:
                    comptime w = 1 << j

                    def raw() raises StatisticsError {
                        x, y
                    } -> Tuple[Float64, Float64]:
                        var r = oracle_snr[w](black_box(x), black_box(y))
                        return r.ratio, r.decibels

                    def centered() raises StatisticsError {
                        x, y
                    } -> Tuple[Float64, Float64]:
                        var r = oracle_snr[w, True](black_box(x), black_box(y))
                        return r.ratio, r.decibels

                    def crest() raises StatisticsError {
                        x
                    } -> Tuple[Float64, Float64]:
                        return crest_factor[w](black_box(x)), Float64(0)

                    measure(n, index, 0, w, sample, raw)
                    measure(n, index, 1, w, sample, centered)
                    measure(n, index, 2, w, sample, crest)


def main() raises:
    header()
    for n in [7, 67, 1027, 16387]:
        for index in [1, 14]:
            run(n, index)
