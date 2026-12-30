"""Time typed classifiers, independent fills and shape-changing reductions."""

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


def updates() raises:
    var schema = axes(129)
    var h = H(schema.copy())
    var data = points(4099)
    var hit = schema.indices(data[0])

    def classify(i: Int) {imm data, imm schema} -> Int:
        keep(data)
        var s = 0
        for p in data:
            var b = schema.indices(p)
            s += b[0] + 3 * b[1] + 7 * b[2] + 11 * b[3]
        return s

    def fill(i: Int) {imm data, imm hit, mut h} -> Int:
        try:
            for p in data:
                _ = h.fill(p)
            keep(h)
            return Int(h.at(hit))
        except:
            abort("fill")

    measure("classify", len(data), "kiln", 16, classify)
    measure("fill", len(data), "kiln", 16, fill)


def reductions(n: Int) raises:
    var schema = axes(n)
    var h = H(schema.copy())
    var data = points(65537)
    for p in data:
        _ = h.fill(p)
    var reps = max(1, 262144 // len(h))

    def construct(i: Int) {imm schema} -> Int:
        try:
            var a = H(schema.copy())
            keep(a)
            return len(a)
        except:
            abort("construct")

    def reorder(i: Int) {imm h, imm n} -> Int:
        try:
            var a = h.project[3, 1](inner=True)
            keep(a)
            return Int(a.at([0, 2]) + 3 * a.at([n // 2, 0]))
        except:
            abort("reorder")

    measure("construct", n, "kiln", reps * 4, construct)
    measure("reorder", n, "kiln", reps, reorder)
    comptime for w in [1, 4, 8, 16]:

        def collapse(i: Int) {imm h} -> Int:
            try:
                var a = h.project[1, 0, width=w]()
                keep(a)
                return Int(a.at([1, 0]) + 3 * a.at([4, 24]))
            except:
                abort("collapse")

        def project(i: Int) {imm h, imm n} -> Int:
            try:
                var a = h.project[1, 3, width=w]()
                keep(a)
                return Int(a.at([4, n]) + 3 * a.at([0, 0]))
            except:
                abort("project")

        def window(i: Int) {imm h, imm n} -> Int:
            try:
                var (a, lost) = h.slice[0, w](6, 18)
                keep(a)
                return Int(
                    lost + a.at([-1, 4, -1, n]) + 3 * a.at([12, 4, 4, n])
                )
            except:
                abort("slice")

        measure("collapse", n, String("w", w), reps, collapse)
        measure("project", n, String("w", w), reps, project)
        measure("slice", n, String("w", w), reps, window)


def main() raises:
    header()
    updates()
    for n in [7, 129, 1023]:
        reductions(n)
