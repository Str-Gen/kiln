"""Measure mixed histogram reductions, cell permutations and merges."""

from std.benchmark import keep
from std.collections import Array
from std.os import abort
from datastructures import (
    MixedAxes,
    MixedHistogram,
    IntegerAxis,
    CategoryAxis,
    VariableAxis,
    HistogramAxis,
    RebinRemainder,
)
from timing import header, measure


comptime H = MixedHistogram[
    IntegerAxis, CategoryAxis[Int], VariableAxis, HistogramAxis
]


def axes(n: Int) raises -> H.Schema:
    return MixedAxes(
        (
            IntegerAxis(-2, 22),
            CategoryAxis[Int]([17, -2, 31, 9]),
            VariableAxis([-4, -2, 0, 0.25, 3]),
            HistogramAxis(n, -1, 1),
        )
    )


def word(mut u: UInt64) -> Int:
    u = u * 6364136223846793005 + 1442695040888963407
    return Int(u >> 32)


def points(n: Int) -> List[H.Point]:
    var data = List[H.Point](capacity=n)
    var u = UInt64(20261230)
    var labels: Array[Int, 6] = [17, -2, 31, 9, 10, -7]
    for _ in range(n):
        var x = word(u) % 30 - 5
        var y = labels[word(u) % 6]
        var z = Float64(word(u) % 41 - 20) / 4
        var t = Float64(word(u) % 641 - 320) / 256
        data.append((x, y, z, t))
    return data^


def run(n: Int) raises:
    var h = H(axes(n))
    var other = H(axes(n))
    var p = points(65537)
    for i in range(len(p)):
        _ = h.fill(p[i])
        if i % 2:
            _ = other.fill(p[i])
    var reps = max(1, 65536 // len(h))

    def copy_table(i: Int) {imm h, n} -> Int:
        try:
            var y = h.copy()
            keep(y)
            return Int(y.at([-1, 4, 0, n]) + 3 * y.at([0, 2, 3, n // 2]))
        except:
            abort("copy")

    measure("copy", n, "kiln", reps, copy_table)
    comptime for w in [1, 4, 8, 16]:
        var tag = String("w", w)

        def exact(i: Int) {imm h, n} -> Int:
            try:
                var y = h.coarsen[2, w](2)
                keep(y)
                return Int(y.at([-1, 4, 0, n]) + 3 * y.at([0, 2, 1, n // 2]))
            except:
                abort("coarsen")

        measure("exact", n, tag, reps, exact)

        def partial(i: Int) {imm h, n} -> Int:
            try:
                var (y, lost) = h.rebin[3, w](3, RebinRemainder.to_overflow)
                keep(y)
                return Int(
                    y.at([-1, 4, 0, n // 3])
                    + 3 * y.at([0, 2, 3, n // 6])
                    + lost
                )
            except:
                abort("rebin")

        measure("tail", n, tag, reps, partial)

        def join(i: Int) {imm h, imm other, n} -> Int:
            try:
                var y = h.merged[w](other)
                keep(y)
                return Int(y.at([-1, 4, 0, n]) + 3 * y.at([0, 2, 3, n // 2]))
            except:
                abort("merge")

        measure("join", n, tag, reps, join)

    def blocks(i: Int) {imm h, n} -> Int:
        try:
            var y = h.copy().permute[1, 0, 2, 3]()
            keep(y)
            return Int(y.at([4, -1, 0, n]) + 3 * y.at([2, 0, 3, n // 2]))
        except:
            abort("block swap")

    measure("blocks", n, "kiln", reps, blocks)

    def reverse_order(i: Int) {imm h, n} -> Int:
        try:
            var y = h.copy().permute[3, 2, 1, 0]()
            keep(y)
            return Int(y.at([n, 0, 4, -1]) + 3 * y.at([n // 2, 3, 2, 0]))
        except:
            abort("reverse")

    measure("reverse", n, "kiln", reps, reverse_order)


def main() raises:
    header()
    for n in [7, 127, 511]:
        run(n)
