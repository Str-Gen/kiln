"""Runs across zero or across an estimated median."""

from std.benchmark import black_box
from datastructures import StatisticsError, runs_test, median_runs_test
from inference_inputs import observations
from inference_timing import header, measure


def run(n: Int, index: Int) raises:
    var a = observations(n, index, False)
    for sample in range(-2, 7):
        for turn in range(4):
            comptime for j in range(4):
                if (turn + sample + 2) % 4 == j:
                    comptime w = 1 << j

                    def zero() raises StatisticsError {
                        a
                    } -> Tuple[Float64, Float64]:
                        var r = runs_test[w](black_box(a))
                        return r.statistic, r.p_value

                    def median() raises StatisticsError {
                        a
                    } -> Tuple[Float64, Float64]:
                        var r = median_runs_test[w](black_box(a))
                        return r.statistic, r.p_value

                    measure(n, index, 0, w, sample, zero)
                    measure(n, index, 1, w, sample, median)


def main() raises:
    header()
    for n in [7, 67, 1027, 16387]:
        for index in [1, 14]:
            run(n, index)
