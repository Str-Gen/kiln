"""Checked narrowing on valid data and early, middle or late errors."""

from std.benchmark import black_box
from datastructures import checked_cast_many
from conversion_inputs import integers, score
from value_timing import header, measure


def main() raises:
    header()
    for n in [7, 257, 4099, 65539]:
        for mode in range(4):
            var a = integers(n, mode)
            for sample in range(-2, 7):
                for turn in range(5):
                    comptime for j in range(5):
                        if (turn + sample + 2) % 5 == j:
                            comptime w = 1 << j

                            def convert() raises {a} -> UInt64:
                                try:
                                    return score(
                                        checked_cast_many[.uint16, w](
                                            black_box(a)
                                        )
                                    )
                                except e:
                                    if case .positive_overflow(i) = e:
                                        return UInt64(1 + i)
                                    raise Error("unexpected conversion error")

                            measure(mode, n, w, sample, convert)
