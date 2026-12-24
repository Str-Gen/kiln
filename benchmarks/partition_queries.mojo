"""Look up a known partition or stop at its first violation."""

from std.benchmark import black_box
from datastructures import partition_point, partitioned_until
from sequence_inputs import Marked, byte_flags
from value_timing import header, measure


def main() raises:
    header()
    for n in [7, 257, 4099, 65539]:
        for mode in [0, 1, 3, 7, 10, 11, 15, 12, 16, 17, 18]:
            var a = byte_flags(n, mode % 10)
            var op = mode // 10
            for sample in range(-2, 7):
                for turn in range(5):
                    comptime for j in range(5):
                        if (turn + sample + 2) % 5 == j:
                            comptime w = 1 if j == 0 else 1 << (j + 2)
                            if op == 0:

                                def run_partition_point() raises {
                                    a, n
                                } -> UInt64:
                                    return 1 + UInt64(
                                        partition_point[w](
                                            black_box(a)[1 : n + 1], Marked()
                                        )
                                    )

                                measure(mode, n, w, sample, run_partition_point)
                            elif op == 1:

                                def run_partitioned_until() raises {
                                    a, n
                                } -> UInt64:
                                    return 1 + UInt64(
                                        partitioned_until[w](
                                            black_box(a)[1 : n + 1], Marked()
                                        )
                                    )

                                measure(
                                    mode, n, w, sample, run_partitioned_until
                                )
