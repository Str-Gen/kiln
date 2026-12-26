"""Time complete error batches on the comparison inputs."""

from std.benchmark import black_box
from datastructures import SpecialFunctionError, erf_inv_many, erfc_inv_many
from probability_inputs import error_point
from gamma_timing import header, measure, points


def run(n: Int, index: Int) raises:
    var a = List[Float64](capacity=n)
    var b = List[Float64](capacity=n)
    for i in range(n):
        var (a0, b0) = error_point(i % 1027, index)
        a.append(a0)
        b.append(b0)

    for sample in range(-2, 7):
        for turn in range(4):
            comptime for j in range(4):
                if (turn + sample + 2) % 4 == j:
                    comptime w = 1 << j

                    def central() raises SpecialFunctionError {a} -> Float64:
                        return points(erf_inv_many[w](black_box(a)))

                    measure(n, index, 0, w, sample, central)

                    def complement() raises SpecialFunctionError {b} -> Float64:
                        return points(erfc_inv_many[w](black_box(b)))

                    measure(n, index, 1, w, sample, complement)


def main() raises:
    header()
    for n in [7, 67, 1027]:
        for index in [0, 1, 2, 3, 4, 5]:
            run(n, index)
