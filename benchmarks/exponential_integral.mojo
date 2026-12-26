"""Time complete integral batches on the comparison inputs."""

from std.benchmark import black_box
from datastructures import SpecialFunctionError, expint_ei_many, expint_n_many
from transcendental_inputs import integral_point
from gamma_timing import header, measure, points


def run(n: Int, index: Int) raises:
    var a = List[Float64](capacity=n)
    var b = List[Float64](capacity=n)
    for i in range(n):
        var (x, y) = integral_point(i % 1027, index)
        a.append(x)
        b.append(y)

    for sample in range(-2, 7):
        for turn in range(4):
            comptime for j in range(4):
                if (turn + sample + 2) % 4 == j:
                    comptime w = 1 << j

                    def principal() raises SpecialFunctionError {a} -> Float64:
                        return points(expint_ei_many[w](black_box(a)))

                    measure(n, index, 0, w, sample, principal)

                    def e0() raises SpecialFunctionError {b} -> Float64:
                        return points(expint_n_many[0, w](black_box(b)))

                    measure(n, index, 1, w, sample, e0)

                    def e1() raises SpecialFunctionError {b} -> Float64:
                        return points(expint_n_many[1, w](black_box(b)))

                    measure(n, index, 2, w, sample, e1)

                    def e3() raises SpecialFunctionError {b} -> Float64:
                        return points(expint_n_many[3, w](black_box(b)))

                    measure(n, index, 3, w, sample, e3)

                    def e37() raises SpecialFunctionError {b} -> Float64:
                        return points(expint_n_many[37, w](black_box(b)))

                    measure(n, index, 4, w, sample, e37)


def main() raises:
    header()
    for n in [7, 67, 1027]:
        for index in [0, 1, 2, 3, 6]:
            run(n, index)
