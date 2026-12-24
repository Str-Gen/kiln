"""Pull a prefix of an affine transform or collect all results."""

from std.benchmark import black_box
from std.collections import ImmSpan
from datastructures import StridedView, transformed, transform_lanes
from view_inputs import source, spacing, start, Project
from view_timing import score, prefix, materialize
from value_timing import header, measure


def run[short: Bool](n: Int, j: Int) raises:
    var xs = source(n, j)
    var a = StridedView[Int, _](ImmSpan(xs), spacing(j), start=start(n, j))

    for sample in range(-2, 7):
        for turn in range(8):
            comptime for p in range(8):
                if (turn + sample + 2) % 8 == p:
                    comptime w = (1 << p) // 2

                    def consume() raises {a, j} -> UInt64:
                        comptime if w == 0:

                            def affine(var x: Int) {j} -> Int:
                                return 3 * x + j

                            var stream = transformed(black_box(a), affine)
                            comptime if short:
                                return prefix(stream)
                            else:
                                return materialize(stream, len(a))
                        else:
                            var stream = transform_lanes[w](
                                black_box(a), Project(j)
                            )
                            comptime if short:
                                return prefix(stream)
                            else:
                                return score(stream.collect())

                    measure(j + 8 * Int(short), n, w, sample, consume)


def main() raises:
    header()
    for n in [7, 65, 1027, 65539]:
        for j in [0, 4, 5, 7]:
            run[False](n, j)
            run[True](n, j)
