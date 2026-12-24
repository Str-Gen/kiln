"""Time indexed_view with consumed results and deterministic inputs."""

from std.benchmark import black_box
from std.collections import ImmSpan
from datastructures import (
    StridedView,
    indexed_view,
    indexed_lanes,
    pack_strided,
)
from composition_inputs import corpus, WithIndex
from composition_consumer import score
from value_timing import header, measure


def query[w: Int](row: ImmSpan[UInt8, _], op: Int) raises -> UInt64:
    var v = StridedView[UInt8, _](row, 1).reversed()
    if op == 0:
        var it = indexed_lanes[w](indexed_view(v, start=17), WithIndex())
        return score(it.collect())
    if op == 1:
        return score(pack_strided[w](v))
    return score(pack_strided[w](v.every(2 if op == 2 else 5)))


def main() raises:
    header()
    comptime widths = [1, 2, 4, 8, 16]
    comptime count = len(widths)
    for n in [7, 257, 4099, 65521]:
        for mode in [1, 4, 7, 101, 104, 107, 201, 204, 207, 301, 304, 307]:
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
