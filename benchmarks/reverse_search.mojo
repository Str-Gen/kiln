"""Last equal, unequal, marked and unmarked positions."""

from std.benchmark import black_box
from datastructures import (
    find_last,
    find_last_not,
    find_last_if,
    find_last_if_not,
)
from sequence_inputs import Marked, byte_flags
from value_timing import header, measure


def main() raises:
    header()
    for n in [7, 257, 4099, 65539]:
        for mode in [1, 0, 8, 10, 12, 13, 20, 23, 27, 29, 31, 35]:
            var a = byte_flags(n, mode % 10)
            var op = mode // 10
            for sample in range(-2, 7):
                for turn in range(5):
                    comptime for j in range(5):
                        if (turn + sample + 2) % 5 == j:
                            comptime w = 1 if j == 0 else 1 << (j + 2)
                            if op == 0:

                                def run_find_last() raises {a, n} -> UInt64:
                                    return 1 + UInt64(
                                        find_last[w](
                                            black_box(a)[1 : n + 1], UInt8(0)
                                        )
                                    )

                                measure(mode, n, w, sample, run_find_last)
                            elif op == 1:

                                def run_find_last_not() raises {a, n} -> UInt64:
                                    return 1 + UInt64(
                                        find_last_not[w](
                                            black_box(a)[1 : n + 1], UInt8(0)
                                        )
                                    )

                                measure(mode, n, w, sample, run_find_last_not)
                            elif op == 2:

                                def run_find_last_if() raises {a, n} -> UInt64:
                                    return 1 + UInt64(
                                        find_last_if[w](
                                            black_box(a)[1 : n + 1], Marked()
                                        )
                                    )

                                measure(mode, n, w, sample, run_find_last_if)
                            elif op == 3:

                                def run_find_last_if_not() raises {
                                    a, n
                                } -> UInt64:
                                    return 1 + UInt64(
                                        find_last_if_not[w](
                                            black_box(a)[1 : n + 1], Marked()
                                        )
                                    )

                                measure(
                                    mode, n, w, sample, run_find_last_if_not
                                )
