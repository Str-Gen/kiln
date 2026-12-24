"""Compare copy, update and first outside position on ordered bounds."""

from std.benchmark import black_box
from datastructures import clamp_range, clamped_range, first_unclamped
from conversion_inputs import integers, score
from value_timing import header, measure


def main() raises:
    header()
    for n in [7, 257, 4099, 65539]:
        var a = integers(n, 0)
        var late = integers(n, 3)
        for sample in range(-2, 7):
            for turn in range(5):
                comptime for j in range(5):
                    if (turn + sample + 2) % 5 == j:
                        comptime w = 1 << j

                        def copy() raises {a} -> UInt64:
                            return score(
                                clamped_range[w](
                                    black_box(a), Int32(8192), Int32(57343)
                                )
                            )

                        def update() raises {a} -> UInt64:
                            var values = black_box(a).copy()
                            clamp_range[w](values, Int32(8192), Int32(57343))
                            return score(values)

                        def first() raises {a} -> UInt64:
                            return 1 + UInt64(
                                first_unclamped[w](
                                    black_box(a), Int32(8192), Int32(57343)
                                )
                            )

                        def last() raises {late} -> UInt64:
                            return 1 + UInt64(
                                first_unclamped[w](
                                    black_box(late), Int32(0), Int32(65535)
                                )
                            )

                        def all_valid() raises {a} -> UInt64:
                            return 1 + UInt64(
                                first_unclamped[w](
                                    black_box(a), Int32(0), Int32(65535)
                                )
                            )

                        measure(0, n, w, sample, copy)
                        measure(1, n, w, sample, update)
                        measure(2, n, w, sample, first)
                        measure(3, n, w, sample, last)
                        measure(4, n, w, sample, all_valid)
