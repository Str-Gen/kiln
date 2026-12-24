"""Time literal search with generated inputs and consumed results."""

from std.benchmark import black_box
from datastructures import literal_matches, split_literal, BoyerMoorePattern
from token_inputs import corpus, needle
from token_consumer import offsets
from value_timing import header, measure


def main() raises:
    header()
    for n in [7, 257, 4099, 65521]:
        for mode in [0, 1, 2, 3, 4, 6, 8, 9, 10, 11, 101, 103, 109, 203, 209]:
            var g = mode % 100
            var op = mode // 100
            var a = corpus(n, g, 1)
            var sub = needle(g)
            var pattern = BoyerMoorePattern(sub)
            for sample in range(-2, 7):
                for turn in range(5):
                    comptime for j in range(5):
                        if (turn + sample + 2) % 5 == j:
                            comptime w = 1 if j == 0 else 1 << (j + 2)
                            if op == 0:

                                def matches() raises {a, n, pattern} -> UInt64:
                                    var row = black_box(a)[1 : n + 1]
                                    return offsets(
                                        literal_matches[w](row, pattern)
                                    )

                                measure(mode, n, w, sample, matches)
                            elif op == 1:

                                def split() raises {a, n, pattern} -> UInt64:
                                    var row = black_box(a)[1 : n + 1]
                                    return offsets(
                                        split_literal[w](row, pattern)
                                    )

                                measure(mode, n, w, sample, split)
                            elif op == 2:

                                def prefix() raises {a, n, pattern} -> UInt64:
                                    var row = black_box(a)[1 : n + 1]
                                    return offsets[True](
                                        literal_matches[w](row, pattern)
                                    )

                                measure(mode, n, w, sample, prefix)
