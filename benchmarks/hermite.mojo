"""Measure complete hermite batches at several degrees."""

from std.benchmark import black_box
from datastructures import SpecialFunctionError, hermite_many
from orthogonal_inputs import coordinate, degree
from gamma_timing import header, measure, points


def run(n: Int, index: Int) raises:
    var a = List[Float64](capacity=n)
    var d = degree(index)
    for i in range(n):
        var u = coordinate(i, index)
        a.append(u * 4)
    for sample in range(-2, 7):
        for turn in range(4):
            comptime for j in range(4):
                if (turn + sample + 2) % 4 == j:
                    comptime w = 1 << j

                    def physics() raises SpecialFunctionError {a, d} -> Float64:
                        return points(hermite_many[w](d, black_box(a)))

                    measure(n, index, 0, w, sample, physics)

                    def probability() raises SpecialFunctionError {
                        a, d
                    } -> Float64:
                        return points(
                            hermite_many[w, probabilists=True](d, black_box(a))
                        )

                    measure(n, index, 1, w, sample, probability)

                    def physics_second() raises SpecialFunctionError {
                        a, d
                    } -> Float64:
                        return points(
                            hermite_many[w, derivative=2](d, black_box(a))
                        )

                    measure(n, index, 2, w, sample, physics_second)

                    def probability_first() raises SpecialFunctionError {
                        a, d
                    } -> Float64:
                        return points(
                            hermite_many[w, probabilists=True, derivative=1](
                                d, black_box(a)
                            )
                        )

                    measure(n, index, 3, w, sample, probability_first)


def main() raises:
    header()
    for n in [7, 67, 1027]:
        for index in [0, 2, 4, 6, 7]:
            run(n, index)
