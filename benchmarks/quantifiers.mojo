"""All, any, none and exactly one over marked bytes."""

from std.benchmark import black_box
from datastructures import all_of, any_of, none_of, one_of
from sequence_inputs import Marked, byte_flags
from value_timing import header, measure


def main() raises:
    header()
    for n in [7, 257, 4099, 65539]:
        for mode in [1, 0, 7, 10, 12, 13, 20, 26, 30, 32, 34, 31, 39, 36]:
            var a = byte_flags(n, mode % 10)
            var op = mode // 10
            for sample in range(-2, 7):
                for turn in range(5):
                    comptime for j in range(5):
                        if (turn + sample + 2) % 5 == j:
                            comptime w = 1 if j == 0 else 1 << (j + 2)
                            if op == 0:

                                def run_all_of() raises {a, n} -> UInt64:
                                    return 1 + UInt64(
                                        all_of[w](
                                            black_box(a)[1 : n + 1], Marked()
                                        )
                                    )

                                measure(mode, n, w, sample, run_all_of)
                            elif op == 1:

                                def run_any_of() raises {a, n} -> UInt64:
                                    return 1 + UInt64(
                                        any_of[w](
                                            black_box(a)[1 : n + 1], Marked()
                                        )
                                    )

                                measure(mode, n, w, sample, run_any_of)
                            elif op == 2:

                                def run_none_of() raises {a, n} -> UInt64:
                                    return 1 + UInt64(
                                        none_of[w](
                                            black_box(a)[1 : n + 1], Marked()
                                        )
                                    )

                                measure(mode, n, w, sample, run_none_of)
                            elif op == 3:

                                def run_one_of() raises {a, n} -> UInt64:
                                    return 1 + UInt64(
                                        one_of[w](
                                            black_box(a)[1 : n + 1], Marked()
                                        )
                                    )

                                measure(mode, n, w, sample, run_one_of)
