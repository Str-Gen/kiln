"""Time uniqued with consumed results and deterministic inputs."""

from std.benchmark import black_box
from std.collections import ImmSpan
from datastructures import StridedView, unique_lanes
from composition_inputs import corpus
from composition_consumer import score, consume
from value_timing import header, measure


def query[w: Int](row: ImmSpan[UInt8, _], op: Int) raises -> UInt64:
    if op == 0:
        var it = unique_lanes[w](row)
        return score(it.collect())
    if op == 1:
        return consume(unique_lanes[w](row))
    if op == 2:
        return consume[True](unique_lanes[w](row))
    var v = StridedView[UInt8, _](row, 1).reversed().every(2)
    var it = unique_lanes[w](v)
    return score(it.collect())


def main() raises:
    header()
    comptime widths = [1, 4, 8, 16, 32, 64]
    comptime count = len(widths)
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
            100,
            103,
            104,
            107,
            200,
            203,
            204,
            208,
            301,
            304,
            307,
        ]:
            var a = corpus(n, mode % 100, 1)
            var op = mode // 100
            for sample in range(-2, 7):
                for turn in range(count):
                    comptime for j in range(count):
                        if (turn + sample + 2) % count == j:
                            comptime w = widths[j]

                            def run() raises {a, n, op} -> UInt64:
                                return query[w](black_box(a)[1 : n + 1], op)

                            measure(mode, n, w, sample, run)
