"""Measure complete jacobi batches by degree and input length."""

from std.benchmark import black_box
from datastructures import SpecialFunctionError, jacobi_many
from orthogonal_inputs import coordinate, degree

from gamma_timing import header, measure, points


def run(size: Int, g: Int) raises:
    var n = degree(g)
    var a = List[Float64](capacity=size)

    for i in range(size):
        a.append(coordinate(i, g))

    for sample in range(-2, 7):
        for turn in range(4):
            comptime for j in range(4):
                if (turn + sample + 2) % 4 == j:
                    comptime w = 1 << j

                    def symmetric() raises SpecialFunctionError {
                        a, n
                    } -> Float64:
                        return points(jacobi_many[w](n, 0, 0, black_box(a)))

                    measure(size, g, 0, w, sample, symmetric)

                    def left_heavy() raises SpecialFunctionError {
                        a, n
                    } -> Float64:
                        return points(
                            jacobi_many[w](n, -0.75, 1.25, black_box(a))
                        )

                    measure(size, g, 1, w, sample, left_heavy)

                    def right_heavy() raises SpecialFunctionError {
                        a, n
                    } -> Float64:
                        return points(
                            jacobi_many[w](n, 2.5, -0.5, black_box(a))
                        )

                    measure(size, g, 2, w, sample, right_heavy)

                    def third_derivative() raises SpecialFunctionError {
                        a, n
                    } -> Float64:
                        return points(jacobi_many[w, 3](n, 1, 2, black_box(a)))

                    measure(size, g, 3, w, sample, third_derivative)


def main() raises:
    header()
    for size in [7, 67, 1027]:
        for g in [0, 2, 4, 6, 7]:
            run(size, g)
