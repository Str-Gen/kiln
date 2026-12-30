"""Time byte map construction, repeated application and local equalization."""

from std.benchmark import black_box, keep
from std.collections import Array, ImmSpan
from std.os import abort
from datastructures import (
    GrayView,
    ColorView,
    PixelOrder,
    histogram_match_map,
    match_histogram,
    match_color_histogram,
    clipped_histogram,
    equalize_clipped,
    equalize_adaptive,
)
from timing import header, measure


def _bytes(n: Int, seed: Int) -> List[UInt8]:
    var outp = List[UInt8](capacity=n + 1)
    var u = UInt64(seed)
    for _ in range(n + 1):
        u = u * 6364136223846793005 + 1442695040888963407
        outp.append(UInt8(u >> 32))
    return outp^


def _consume(x: List[UInt8]) -> Int:
    keep(x)
    return (
        len(x) + Int(x[0]) + 3 * Int(x[len(x) // 2]) + 11 * Int(x[len(x) - 1])
    )


def _counts():
    var hist = Array[Int, 256](fill=0)
    for i in range(256):
        hist[i] = 53 if i < 64 else 3 + Int(i < 192)

    def redistribute(i: Int) {imm hist} -> Int:
        try:
            var y = clipped_histogram(black_box(ImmSpan(hist)), 2)
            keep(y)
            return y[0] + 3 * y[128] + 11 * y[255]
        except:
            abort("counts")

    measure("counts", 256, "kiln", 1024, redistribute)


def _run(n: Int) raises:
    var scene = _bytes(n * n, 20261230)
    var refdata = _bytes(n * n, 20261231)
    var colors = _bytes(4 * n * n, 20261232)
    var refcolors = _bytes(3 * n * n, 20261233)
    var skew = scene.copy()
    for i in range(1, len(skew)):
        if i % 7:
            skew[i] = 77
    var a = GrayView(ImmSpan(scene), n, n, offset=1)
    var b = GrayView(ImmSpan(refdata), n, n, offset=1, stride=n)
    var c = ColorView(ImmSpan(colors), n, n, order=PixelOrder.bgra, offset=1)
    var d = ColorView(ImmSpan(refcolors), n, n, offset=1)
    var e = GrayView(ImmSpan(skew), n, n, offset=1)
    var table = histogram_match_map(a, b)
    var reps = max(2, 16384 // (n * n))

    var start_key = scene[1]
    var end_key = scene[len(scene) - 1]

    def make(i: Int) {imm a, imm b, imm start_key, imm end_key} -> Int:
        try:
            var t = histogram_match_map(black_box(a), b)
            keep(t)
            return Int(t[start_key]) + 3 * Int(t[end_key])
        except:
            abort("map")

    measure("map", n, "kiln", reps, make)
    comptime for w in [1, 2, 4, 8, 16]:
        var label = String("w", w)

        def apply(i: Int) {imm a, imm table} -> Int:
            return _consume(table.apply[w](black_box(a)))

        def gray(i: Int) {imm a, imm b} -> Int:
            try:
                return _consume(match_histogram[w](black_box(a), b))
            except:
                abort("gray")

        def color(i: Int) {imm c, imm d} -> Int:
            try:
                return _consume(match_color_histogram[w](black_box(c), d))
            except:
                abort("color")

        def clipped(i: Int) {imm e} -> Int:
            try:
                return _consume(equalize_clipped[w](black_box(e), 3))
            except:
                abort("clipped")

        def tiled(i: Int) {imm a} -> Int:
            try:
                return _consume(equalize_adaptive[w](black_box(a), 31, 31, 256))
            except:
                abort("tiled")

        def partial(i: Int) {imm e} -> Int:
            try:
                return _consume(equalize_adaptive[w](black_box(e), 32, 24, 3))
            except:
                abort("partial")

        measure("apply", n, label, max(8, 262144 // (n * n)), apply)
        measure("gray", n, label, reps, gray)
        measure("color", n, label, reps, color)
        measure("clipped", n, label, reps, clipped)
        measure("tiled", n, label, reps, tiled)
        measure("partial", n, label, reps, partial)


def main() raises:
    header()
    _counts()
    for n in [31, 93, 217, 465]:
        _run(n)
