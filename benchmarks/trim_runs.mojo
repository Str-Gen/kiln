"""Time trim runs with generated inputs and consumed results."""

from std.benchmark import black_box
from datastructures import trim_fill, trim_runs
from token_inputs import corpus, filling
from token_consumer import bytes_consumed
from value_timing import header, measure


def main() raises:
    header()
    for n in [7, 257, 4099, 65521]:
        for mode in [0, 3, 6, 9, 10, 11, 100, 103, 110, 111, 210, 310, 311]:
            var g = mode % 100
            var op = mode // 100
            var a = corpus(n, g, 1)
            var delete = filling(1)
            var one = filling(2)
            var many = filling(3)
            for sample in range(-2, 7):
                for turn in range(5):
                    comptime for j in range(5):
                        if (turn + sample + 2) % 5 == j:
                            comptime w = 1 if j == 0 else 1 << (j + 2)
                            if op == 0:

                                def compress() raises {a, n} -> UInt64:
                                    var row = black_box(a)[1 : n + 1]
                                    return bytes_consumed(trim_runs[w](row))

                                measure(mode, n, w, sample, compress)
                            elif op == 1:

                                def remove() raises {a, n, delete} -> UInt64:
                                    var row = black_box(a)[1 : n + 1]
                                    return bytes_consumed(
                                        trim_fill[w](row, delete)
                                    )

                                measure(mode, n, w, sample, remove)
                            elif op == 2:

                                def single() raises {a, n, one} -> UInt64:
                                    var row = black_box(a)[1 : n + 1]
                                    return bytes_consumed(
                                        trim_fill[w](row, one)
                                    )

                                measure(mode, n, w, sample, single)
                            elif op == 3:

                                def several() raises {a, n, many} -> UInt64:
                                    var row = black_box(a)[1 : n + 1]
                                    return bytes_consumed(
                                        trim_fill[w](row, many)
                                    )

                                measure(mode, n, w, sample, several)
