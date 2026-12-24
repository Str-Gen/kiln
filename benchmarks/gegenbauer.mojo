"""Measure complete gegenbauer batches at several degrees."""

from std.benchmark import black_box
from datastructures import SpecialFunctionError, gegenbauer_many
from orthogonal_inputs import coordinate, degree
from gamma_timing import header, measure, points


def run(n: Int, index: Int) raises:
    var a = List[Float64](capacity=n)
    var d = degree(index)
    for i in range(n):
        var u = coordinate(i, index)
        a.append(u)
    for sample in range(-2, 7):
        for turn in range(4):
            comptime for j in range(4):
                if (turn + sample + 2) % 4 == j:
                    comptime w = 1 << j

                    def legendre() raises SpecialFunctionError {
                        a, d
                    } -> Float64:
                        return points(gegenbauer_many[w](d, 0.5, black_box(a)))

                    measure(n, index, 0, w, sample, legendre)

                    def negative() raises SpecialFunctionError {
                        a, d
                    } -> Float64:
                        return points(
                            gegenbauer_many[w](d, -0.25, black_box(a))
                        )

                    measure(n, index, 1, w, sample, negative)

                    def positive() raises SpecialFunctionError {
                        a, d
                    } -> Float64:
                        return points(gegenbauer_many[w](d, 2.25, black_box(a)))

                    measure(n, index, 2, w, sample, positive)

                    def second_derivative() raises SpecialFunctionError {
                        a, d
                    } -> Float64:
                        return points(
                            gegenbauer_many[w, derivative=2](
                                d, 1.5, black_box(a)
                            )
                        )

                    measure(n, index, 3, w, sample, second_derivative)


def main() raises:
    header()
    for n in [7, 67, 1027]:
        for index in [0, 2, 4, 6, 7]:
            run(n, index)
