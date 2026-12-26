"""Measure signed log gamma and related positive-domain ratios."""

from std.benchmark import black_box
from datastructures import (
    SpecialFunctionError,
    signed_log_gamma_many,
    gamma_ratio_many,
    gamma_delta_ratio_many,
    log_gamma_ratio_many,
    log_gamma_delta_ratio_many,
)
from gamma_inputs import gamma_point, gamma_pair
from gamma_timing import header, measure, points, signed_points


def run_sign(n: Int, index: Int) raises:
    var x = List[Float64](capacity=n)
    for i in range(n):
        x.append(gamma_point(i % 1027, index))
    for sample in range(-2, 7):
        for turn in range(4):
            comptime for j in range(4):
                if (turn + sample + 2) % 4 == j:
                    comptime w = 1 << j

                    def signed() raises SpecialFunctionError {x} -> Float64:
                        return signed_points(
                            signed_log_gamma_many[w](black_box(x))
                        )

                    measure(n, index, 0, w, sample, signed)


def run_ratio(n: Int, index: Int) raises:
    var x = List[Float64](capacity=n)
    var y = List[Float64](capacity=n)
    var d = List[Float64](capacity=n)
    for i in range(n):
        var (a, b) = gamma_pair(i % 1027, index)
        x.append(a)
        y.append(a + b)
        d.append(b)
    for sample in range(-2, 7):
        for turn in range(4):
            comptime for j in range(4):
                if (turn + sample + 2) % 4 == j:
                    comptime w = 1 << j

                    def ratio() raises SpecialFunctionError {x, y} -> Float64:
                        return points(
                            gamma_ratio_many[w](black_box(x), black_box(y))
                        )

                    def shifted() raises SpecialFunctionError {x, d} -> Float64:
                        return points(
                            gamma_delta_ratio_many[w](
                                black_box(x), black_box(d)
                            )
                        )

                    def log_ratio() raises SpecialFunctionError {
                        x, y
                    } -> Float64:
                        return points(
                            log_gamma_ratio_many[w](black_box(x), black_box(y))
                        )

                    def log_shifted() raises SpecialFunctionError {
                        x, d
                    } -> Float64:
                        return points(
                            log_gamma_delta_ratio_many[w](
                                black_box(x), black_box(d)
                            )
                        )

                    measure(n, index, 1, w, sample, ratio)
                    measure(n, index, 2, w, sample, shifted)
                    measure(n, index, 3, w, sample, log_ratio)
                    measure(n, index, 4, w, sample, log_shifted)


def main() raises:
    header()
    for n in [7, 67, 1027, 8195]:
        for index in [0, 1, 6]:
            run_sign(n, index)
        for index in [0, 1, 2, 3]:
            run_ratio(n, index)
