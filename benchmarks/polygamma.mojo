"""Time complete polygamma batches across argument ranges."""

from std.benchmark import black_box
from datastructures import SpecialFunctionError, polygamma_many
from gamma_inputs import gamma_point
from gamma_timing import header, measure, points


def run(n: Int, index: Int) raises:
    var x = List[Float64](capacity=n)
    for i in range(n):
        var z = gamma_point(i % 1027, index)
        x.append(z / 32 if index == 0 else z)
    for sample in range(-2, 7):
        for turn in range(4):
            comptime for j in range(4):
                if (turn + sample + 2) % 4 == j:
                    comptime w = 1 << j
                    comptime for k in [2, 5, 12, 16]:

                        def evaluate() raises SpecialFunctionError {
                            x
                        } -> Float64:
                            return points(polygamma_many[k, w](black_box(x)))

                        measure(n, index, k, w, sample, evaluate)


def main() raises:
    header()
    for n in [7, 67, 1027, 8195]:
        for index in [0, 1, 6]:
            run(n, index)
