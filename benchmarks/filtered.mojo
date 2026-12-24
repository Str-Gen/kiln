"""Pull a prefix of matches or collect all matches."""

from std.benchmark import black_box
from std.collections import ImmSpan
from datastructures import StridedView, filtered, filter_lanes
from view_inputs import source, spacing, start, Choose, threshold
from view_timing import score, prefix, materialize
from value_timing import header, measure


def run[short: Bool](n: Int, j: Int) raises:
    var xs = source(n, j)
    var a = StridedView[Int, _](ImmSpan(xs), spacing(j), start=start(n, j))
    var low = threshold(j)
    for sample in range(-2, 7):
        for turn in range(8):
            comptime for p in range(8):
                if (turn + sample + 2) % 8 == p:
                    comptime w = (1 << p) // 2

                    def consume() raises {a, low} -> UInt64:
                        comptime if w == 0:

                            def accept(x: Int) {low} -> Bool:
                                return x >= low

                            var stream = filtered(black_box(a), accept)
                            comptime if short:
                                return prefix(stream)
                            else:
                                return materialize(stream, len(a))
                        else:
                            var stream = filter_lanes[w](
                                black_box(a), Choose(low)
                            )
                            comptime if short:
                                return prefix(stream)
                            else:
                                return score(stream.collect())

                    measure(j + 8 * Int(short), n, w, sample, consume)


def main() raises:
    header()
    for n in [7, 65, 1027, 65539]:
        for j in [0, 1, 2, 3, 4, 5, 7]:
            run[False](n, j)
            run[True](n, j)
