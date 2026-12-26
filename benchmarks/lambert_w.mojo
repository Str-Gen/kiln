"""Time complete lambert batches on the comparison inputs."""

from std.benchmark import black_box
from datastructures import (
    SpecialFunctionError,
    lambert_w0_many,
    lambert_wm1_many,
)
from transcendental_inputs import lambert_point
from gamma_timing import header, measure, points


def run(n: Int, index: Int) raises:
    var a = List[Float64](capacity=n)
    var b = List[Float64](capacity=n)
    for i in range(n):
        var (x, y) = lambert_point(i % 1027, index)
        a.append(x)
        b.append(y)

    for sample in range(-2, 7):
        for turn in range(4):
            comptime for j in range(4):
                if (turn + sample + 2) % 4 == j:
                    comptime w = 1 << j

                    def primary() raises SpecialFunctionError {a} -> Float64:
                        return points(lambert_w0_many[w](black_box(a)))

                    measure(n, index, 0, w, sample, primary)

                    def lower() raises SpecialFunctionError {b} -> Float64:
                        return points(lambert_wm1_many[w](black_box(b)))

                    measure(n, index, 1, w, sample, lower)


def main() raises:
    header()
    for n in [7, 67, 1027]:
        for index in [0, 3, 6]:
            run(n, index)
