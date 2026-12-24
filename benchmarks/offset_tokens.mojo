"""Time offset tokens with generated inputs and consumed results."""

from std.benchmark import black_box
from datastructures import offset_tokens
from token_inputs import corpus, schedule
from token_consumer import offsets
from value_timing import header, measure


def main() raises:
    header()
    for n in [7, 257, 4099, 65521]:
        for mode in [
            0,
            1,
            2,
            3,
            4,
            5,
            6,
            7,
            8,
            9,
            10,
            11,
            102,
            107,
            208,
            211,
            301,
        ]:
            var g = mode % 100
            var op = mode // 100
            var a = corpus(n, g, 1)
            var lengths = schedule(g)
            for sample in range(-2, 7):
                for turn in range(4):
                    comptime for j in range(4):
                        if (turn + sample + 2) % 4 == j:
                            comptime w = 1 << j
                            if op == 0:

                                def repeat_partial() raises {
                                    a, n, lengths
                                } -> UInt64:
                                    var row = black_box(a)[1 : n + 1]
                                    return offsets(
                                        offset_tokens[w, True, True](
                                            row, black_box(lengths)
                                        )
                                    )

                                measure(mode, n, w, sample, repeat_partial)
                            elif op == 1:

                                def once_partial() raises {
                                    a, n, lengths
                                } -> UInt64:
                                    var row = black_box(a)[1 : n + 1]
                                    return offsets(
                                        offset_tokens[w, False, True](
                                            row, black_box(lengths)
                                        )
                                    )

                                measure(mode, n, w, sample, once_partial)
                            elif op == 2:

                                def repeat_complete() raises {
                                    a, n, lengths
                                } -> UInt64:
                                    var row = black_box(a)[1 : n + 1]
                                    return offsets(
                                        offset_tokens[w, True, False](
                                            row, black_box(lengths)
                                        )
                                    )

                                measure(mode, n, w, sample, repeat_complete)
                            elif op == 3:

                                def once_complete() raises {
                                    a, n, lengths
                                } -> UInt64:
                                    var row = black_box(a)[1 : n + 1]
                                    return offsets(
                                        offset_tokens[w, False, False](
                                            row, black_box(lengths)
                                        )
                                    )

                                measure(mode, n, w, sample, once_complete)
