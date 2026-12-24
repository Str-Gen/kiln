"""Observe a prefix or the entire pointwise difference of two views."""

from std.benchmark import black_box
from std.collections import ImmSpan
from datastructures import StridedView, zip_view, zip_lanes
from view_inputs import source, spacing, start, Combine
from view_timing import score, prefix
from value_timing import header, measure


def run[short: Bool](n: Int, j: Int) raises:
    var xs = source(n, j)
    var a = StridedView[Int, _](ImmSpan(xs), spacing(j), start=start(n, j))
    var ys = source(n, j, True)
    var b = StridedView[Int, _](
        ImmSpan(ys), spacing(j, True), start=start(n, j, True)
    )
    for sample in range(-2, 7):
        for turn in range(8):
            comptime for p in range(8):
                if (turn + sample + 2) % 8 == p:
                    comptime w = (1 << p) // 2

                    def consume() raises {a, b, j} -> UInt64:
                        var paired = zip_view(black_box(a), black_box(b))
                        comptime if w == 0:
                            comptime if short:
                                var total = 0
                                var i = 0
                                for pair in paired:
                                    i += 1
                                    total += i * (
                                        4096 + (j + 1) * pair[0] - pair[1]
                                    )
                                    if i == 13:
                                        break
                                return UInt64(total)
                            else:
                                var values = List[Int](capacity=len(paired))
                                for pair in paired:
                                    values.append((j + 1) * pair[0] - pair[1])
                                return score(values)
                        else:
                            var stream = zip_lanes[w](paired, Combine(j + 1))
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
