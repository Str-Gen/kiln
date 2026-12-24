"""Ordered prefixes with distinct, tied and inverted neighbors."""

from std.benchmark import black_box
from datastructures import sorted_until
from sequence_inputs import rank_keys
from value_timing import header, measure


def main() raises:
    header()
    for n in [7, 257, 4099, 65539]:
        for mode in [0, 1, 2, 3, 4, 6, 15, 17, 20, 24, 35, 38]:
            var a = rank_keys(n, mode % 10)
            var op = mode // 10
            for sample in range(-2, 7):
                for turn in range(5):
                    comptime for j in range(5):
                        if (turn + sample + 2) % 5 == j:
                            comptime w = 1 << j
                            if op == 0:

                                def run_up() raises {a, n} -> UInt64:
                                    return 1 + UInt64(
                                        sorted_until[width=w](
                                            black_box(a)[1 : n + 1]
                                        )
                                    )

                                measure(mode, n, w, sample, run_up)
                            elif op == 1:

                                def run_down() raises {a, n} -> UInt64:
                                    return 1 + UInt64(
                                        sorted_until[width=w, descending=True](
                                            black_box(a)[1 : n + 1]
                                        )
                                    )

                                measure(mode, n, w, sample, run_down)
                            elif op == 2:

                                def run_strict_up() raises {a, n} -> UInt64:
                                    return 1 + UInt64(
                                        sorted_until[width=w, strict=True](
                                            black_box(a)[1 : n + 1]
                                        )
                                    )

                                measure(mode, n, w, sample, run_strict_up)
                            elif op == 3:

                                def run_strict_down() raises {a, n} -> UInt64:
                                    return 1 + UInt64(
                                        sorted_until[
                                            width=w,
                                            strict=True,
                                            descending=True,
                                        ](black_box(a)[1 : n + 1])
                                    )

                                measure(mode, n, w, sample, run_strict_down)
