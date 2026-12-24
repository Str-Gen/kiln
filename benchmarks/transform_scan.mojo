"""Time transform_scan with consumed results and deterministic inputs."""

from std.benchmark import black_box
from std.collections import ImmSpan
from datastructures import (
    StridedView,
    IntSum,
    IntMax,
    transform_exclusive_scan,
    transform_inclusive_scan,
)
from composition_inputs import corpus, Project, Latest
from composition_consumer import score
from value_timing import header, measure


def query[w: Int](row: ImmSpan[UInt8, _], op: Int) raises -> UInt64:
    if op == 0:
        return score(
            transform_inclusive_scan[IntSum, w](row, Project[False](), 19)
        )
    if op == 1:
        return score(
            transform_exclusive_scan[IntSum, w](row, Project[False](), 19)
        )
    if op == 2:
        return score(
            transform_exclusive_scan[IntMax, w](row, Project[False](), 19)
        )
    if op == 3:
        return score(
            transform_inclusive_scan[Latest, w](row, Project[True](), 19)
        )
    var v = StridedView[UInt8, _](row, 1).reversed().every(2)
    return score(transform_inclusive_scan[IntSum, w](v, Project[False](), 19))


def main() raises:
    header()
    comptime widths = [1, 2, 4, 8, 16]
    comptime count = len(widths)
    for n in [7, 257, 4099, 65521]:
        for mode in [
            0,
            1,
            4,
            7,
            9,
            101,
            104,
            108,
            200,
            202,
            204,
            305,
            308,
            401,
            404,
            407,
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
