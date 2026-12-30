"""Time signed derivative formation separately from box-mean responses."""

from std.benchmark import keep
from std.memory import bitcast
from std.os import abort
from datastructures import (
    GrayView,
    SobelGradient,
    SobelHessian,
    hessian_response,
    harris_response,
)
from timing import header, measure


def _run(cols: Int, rows: Int) raises:
    var n = cols * rows
    var stride = cols + 5
    var data = List[UInt8](length=stride * rows + 1, fill=87)
    var state = UInt64(20261230)
    for y in range(rows):
        for x in range(cols):
            state = state * 6364136223846793005 + 1442695040888963407
            # One-bit samples keep even the C++ binary32 tensor
            # response exact up to the final normalization.
            data[1 + y * stride + x] = UInt8(state >> 63)
    var image = GrayView(Span(data), cols, rows, offset=1, stride=stride)
    var g = SobelGradient[8](image)
    var h = SobelHessian[8](g)
    var reps = max(2, 65536 // n)
    var mid = n // 2
    comptime for w in [1, 4, 8, 16]:
        var tag = String("w", w)

        def gradient(i: Int) {imm image, imm mid} -> Int:
            try:
                var a = SobelGradient[w](image)
                keep(a)
                return Int(a.dx()[mid]) + Int(a.dy()[mid])
            except:
                abort("gradient")

        def second(i: Int) {imm g, imm mid} -> Int:
            try:
                var a = SobelHessian[w](g)
                keep(a)
                return Int(a.dxx()[mid]) + Int(a.dxy()[mid]) + Int(a.dyy()[mid])
            except:
                abort("second")

        measure("gradient", n, tag, reps, gradient)
        measure("second", n, tag, reps, second)
        for radius in [0, 1, 3]:

            def determinant(i: Int) {imm h, imm mid, imm radius} -> Int:
                try:
                    var out = hessian_response[w](h, radius)
                    keep(out)
                    return Int(bitcast[.uint64](out[mid]) >> 32)
                except:
                    abort("determinant")

            def corner(i: Int) {imm g, imm mid, imm radius} -> Int:
                try:
                    var out = harris_response[w](g, radius, 0.0625)
                    keep(out)
                    return Int(bitcast[.uint64](out[mid]) >> 32)
                except:
                    abort("corner")

            measure(String("det-", radius), n, tag, reps, determinant)
            measure(String("corner-", radius), n, tag, reps, corner)


def main() raises:
    header()
    _run(9, 7)
    _run(129, 65)
    _run(513, 257)
