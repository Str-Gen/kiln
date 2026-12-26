"""Measure line fits at four response laws."""

from std.benchmark import black_box
from datastructures import StatisticsError, linear_regression
from inference_inputs import observations
from inference_timing import header, measure
from model_inputs import response


def run(n: Int, index: Int) raises:
    var x = observations(n, index, False)
    for mode in range(4):
        var y = response(n, index, mode, x)
        for sample in range(-2, 7):
            for turn in range(4):
                comptime for j in range(4):
                    if (turn + sample + 2) % 4 == j:
                        comptime w = 1 << j

                        def fit() raises StatisticsError {
                            x, y
                        } -> Tuple[Float64, Float64]:
                            var r = linear_regression[w](
                                black_box(x), black_box(y)
                            )
                            return r.intercept, r.slope + 8 * r.r_squared

                        measure(n, index, mode, w, sample, fit)


def main() raises:
    header()
    for n in [7, 67, 1027, 16387]:
        for index in [1, 14]:
            run(n, index)
