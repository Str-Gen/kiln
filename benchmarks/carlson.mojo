"""Consume all four real symmetric integral batches at each lane width."""

from std.benchmark import black_box

from datastructures import SpecialFunctionError
from carlson_inputs import CarlsonInputs
from gamma_timing import header, measure, points


def main() raises:
    header()
    comptime widths = [1, 2, 4, 8]
    comptime count = len(widths)
    for n in [13, 67, 1027]:
        for group in [0, 1, 2, 4, 5, 6]:
            var inputs = CarlsonInputs(n, group)
            for op in range(4):
                for sample in range(-2, 7):
                    for turn in range(count):
                        comptime for j in range(count):
                            if (turn + sample + 2) % count == j:
                                comptime width = widths[j]

                                def run() raises SpecialFunctionError {
                                    inputs, op
                                } -> Float64:
                                    return points(
                                        black_box(inputs).values[width](op)
                                    )

                                measure(n, group, op, width, sample, run)
