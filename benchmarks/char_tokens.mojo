"""Time char tokens with generated inputs and consumed results."""

from std.benchmark import black_box
from datastructures import ByteSeparators, char_tokens
from token_inputs import corpus
from token_consumer import offsets
from value_timing import header, measure


def main() raises:
    header()
    for n in [7, 257, 4099, 65521]:
        for mode in [0, 1, 2, 3, 4, 7, 10, 11, 101, 102, 103, 110, 111, 203]:
            var g = mode % 100
            var op = mode // 100
            var a = corpus(n, g, 1)
            var policy = ByteSeparators(
                StringSpan(", \t\r\n\x0b\x0c").as_bytes(),
                StringSpan("+=:").as_bytes(),
            )
            for sample in range(-2, 7):
                for turn in range(5):
                    comptime for j in range(5):
                        if (turn + sample + 2) % 5 == j:
                            comptime w = 1 if j == 0 else 1 << (j + 2)
                            if op == 0:

                                def drop() raises {a, n, policy} -> UInt64:
                                    var row = black_box(a)[1 : n + 1]
                                    return offsets(
                                        char_tokens[w](row, policy.copy())
                                    )

                                measure(mode, n, w, sample, drop)
                            elif op == 1:

                                def retain() raises {a, n, policy} -> UInt64:
                                    var row = black_box(a)[1 : n + 1]
                                    return offsets(
                                        char_tokens[w, True](row, policy.copy())
                                    )

                                measure(mode, n, w, sample, retain)
                            elif op == 2:

                                def prefix() raises {a, n, policy} -> UInt64:
                                    var row = black_box(a)[1 : n + 1]
                                    return offsets[True](
                                        char_tokens[w](row, policy.copy())
                                    )

                                measure(mode, n, w, sample, prefix)
