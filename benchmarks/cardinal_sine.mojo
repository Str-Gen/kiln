"""Time complete sine batches on the comparison inputs."""

from std.benchmark import black_box
from datastructures import (
    SpecialFunctionError,
    sinc_many,
    sinc_derivative_many,
    sinc_radians_many,
)
from transcendental_inputs import sine_point
from gamma_timing import header, measure, points


def run(n: Int, index: Int) raises:
    var a = List[Float64](capacity=n)

    for i in range(n):
        a.append(sine_point(i % 1027, index))

    for sample in range(-2, 7):
        for turn in range(4):
            comptime for j in range(4):
                if (turn + sample + 2) % 4 == j:
                    comptime w = 1 << j

                    def normalized() raises SpecialFunctionError {a} -> Float64:
                        return points(sinc_many[w](black_box(a)))

                    measure(n, index, 0, w, sample, normalized)

                    def derivative() raises SpecialFunctionError {a} -> Float64:
                        return points(sinc_derivative_many[w](black_box(a)))

                    measure(n, index, 1, w, sample, derivative)

                    def radians() raises SpecialFunctionError {a} -> Float64:
                        return points(sinc_radians_many[w](black_box(a)))

                    measure(n, index, 2, w, sample, radians)


def main() raises:
    header()
    for n in [7, 67, 1027]:
        for index in [0, 1, 2, 3, 4, 5, 6]:
            run(n, index)
