"""Scalar raster operations with checked padded views."""

from std.testing import assert_equal
from std.benchmark import keep
from std.time import perf_counter_ns
from datastructures import (
    bilinear_resize,
    EdgeMode,
    separable_convolution,
    SummedAreaTable,
    GrayView,
)
from timing import header, report


def _pixels(n: Int) -> List[UInt8]:
    var data = List[UInt8](capacity=n)
    for i in range(n):
        data.append(UInt8((17 * i + 5) % 251))
    return data^


def _measure(
    label: StringSpan,
    n: Int,
    variant: StringSpan,
    turns: Int,
    operation: Some[def(Int) raises -> Int],
) raises:
    for sample in range(-2, 7):
        var check = 0
        var start = perf_counter_ns()
        for i in range(turns):
            check += operation(i % 2)
        report(
            label, n, variant, sample, turns, perf_counter_ns() - start, check
        )


def _rows(n: Int, pad: Int, sign: Int, label: StringSpan) raises:
    var pitch = (n + 1 + pad) * sign
    var offset = 3 + (16 * (n + 1 + pad) if sign < 0 else 0)
    var data = _pixels(7 + 17 * (n + 1 + pad))
    var src = GrayView(Span(data), n + 1, 17, stride=pitch, offset=offset)

    def scan(v: Int) raises {src, n} -> Int:
        var part = src.window(v, 0, n, 17)
        var total = 0
        for row in part.rows():
            for value in row:
                total += Int(value)
        keep(total)
        return total

    for v in range(2):
        var expected = 0
        var window = src.window(v, 0, n, 17)
        for y in range(17):
            for x in range(n):
                var value = (17 * (offset + y * pitch + v + x) + 5) % 251
                assert_equal(window[x, y], UInt8(value))
                expected += value
        assert_equal(scan(v), expected)
    _measure(label, n, "scalar", max(2, min(8192, 1048576 // (17 * n))), scan)


def _area(n: Int, pad: Int, sign: Int, label: StringSpan) raises:
    var pitch = (n + pad) * sign
    var offset = 3 + (16 * (n + pad) if sign < 0 else 0)
    var data = _pixels(7 + 17 * (n + pad))
    var src = GrayView(Span(data), n, 17, stride=pitch, offset=offset)
    var table = SummedAreaTable(src)
    var totals = List[Int]()
    for v in range(2):
        var x0 = v * (n // 2)
        var y0 = v * 7
        var total = 0
        for y in range(y0, 17):
            for x in range(x0, n):
                total += Int(data[offset + y * pitch + x])
        totals.append(total)
        assert_equal(
            table.rectangle_sum(x0, y0, n - x0, 17 - y0), UInt64(total)
        )
    # Check every inclusive prefix against an independent column sweep.
    var sums = List[UInt64](length=n, fill=0)
    for y in range(17):
        var running = UInt64(0)
        for x in range(n):
            sums[x] += UInt64(data[offset + y * pitch + x])
            running += sums[x]
            assert_equal(table.rectangle_sum(0, 0, x + 1, y + 1), running)

    def construct(v: Int) raises {src, n} -> Int:
        keep(src)
        var built = SummedAreaTable(src)
        keep(built)
        var x0 = v * (n // 2)
        return Int(built.rectangle_sum(x0, 7 * v, n - x0, 17 - 7 * v))

    def query(v: Int) raises {table, n} -> Int:
        keep(table)
        var x0 = v * (n // 2)
        var total = Int(table.rectangle_sum(x0, 7 * v, n - x0, 17 - 7 * v))
        keep(total)
        return total

    for v in range(2):
        assert_equal(construct(v), totals[v])
        assert_equal(query(v), totals[v])
    _measure(
        label, n, "build", max(2, min(4096, 524288 // (17 * n))), construct
    )
    _measure(label, n, "query", 16384, query)


def _conv_index(i: Int, n: Int, edge: EdgeMode) -> Int:
    if i >= 0 and i < n:
        return i
    if edge == EdgeMode.zero:
        return -1
    if n == 1 or edge == EdgeMode.clamp:
        return min(max(i, 0), n - 1)
    var pos = i
    while pos < 0 or pos >= n:
        pos = -pos if pos < 0 else 2 * n - 2 - pos
    return pos


def _conv(
    n: Int, pad: Int, sign: Int, edge: EdgeMode, label: StringSpan
) raises:
    var hx: List[Float64] = [-0.125, 0.125, 0.375, 0.625, 0.875]
    var hy: List[Float64] = [0.75, 0.5, 0.25]
    var pitch = (n + 1 + pad) * sign
    var offset = 3 + (16 * (n + 1 + pad) if sign < 0 else 0)
    var data = _pixels(7 + 17 * (n + 1 + pad))
    var src = GrayView(Span(data), n + 1, 17, stride=pitch, offset=offset)
    for v in range(2):
        var img = src.window(v, 0, n, 17)
        var dst = separable_convolution(img, hx, hy, edge=edge)
        assert_equal(len(dst), 17 * n)
        for y in range(17):
            for x in range(n):
                var value = Float64(0)
                for j in range(3):
                    var sy = _conv_index(y + 1 - j, 17, edge)
                    for i in range(5):
                        var sx = _conv_index(x + 2 - i, n, edge)
                        if sx >= 0 and sy >= 0:
                            value += (
                                Float64(data[offset + sy * pitch + v + sx])
                                * hx[i]
                                * hy[j]
                            )
                assert_equal(dst[y * n + x], value)

    def apply(v: Int) raises {src, n, hx, hy, edge} -> Int:
        var dst = separable_convolution(
            src.window(v, 0, n, 17), hx, hy, edge=edge
        )
        keep(dst)
        return len(dst) + Int(32 * (dst[0] + dst[len(dst) - 1]))

    _measure(label, n, "scalar", max(2, min(4096, 65536 // (17 * n))), apply)


def _resize(
    n: Int, w: Int, h: Int, pad: Int, sign: Int, label: StringSpan
) raises:
    var pitch = (w + 1 + pad) * sign
    var offset = 3 + ((h - 1) * (w + 1 + pad) if sign < 0 else 0)
    var data = _pixels(7 + h * (w + 1 + pad))
    var src = GrayView(Span(data), w + 1, h, stride=pitch, offset=offset)
    for v in range(2):
        var dst = bilinear_resize(src.window(v, 0, w, h), n, 16)
        assert_equal(len(dst), 16 * n)
        for y in range(16):
            var sy = min(
                Float64(h - 1),
                max(Float64(0), (Float64(y) + 0.5) * Float64(h) / 16 - 0.5),
            )
            var y0 = Int(sy)
            var y1 = min(h - 1, y0 + 1)
            var b = sy - Float64(y0)
            for x in range(n):
                var sx = min(
                    Float64(w - 1),
                    max(
                        Float64(0),
                        (Float64(x) + 0.5) * Float64(w) / Float64(n) - 0.5,
                    ),
                )
                var x0 = Int(sx)
                var x1 = min(w - 1, x0 + 1)
                var a = sx - Float64(x0)
                var p = offset + v + y0 * pitch
                var q = offset + v + y1 * pitch
                var value = (
                    (1 - b) * (1 - a) * Float64(data[p + x0])
                    + (1 - b) * a * Float64(data[p + x1])
                    + b * (1 - a) * Float64(data[q + x0])
                    + b * a * Float64(data[q + x1])
                )
                assert_equal(dst[y * n + x], UInt8(Int(value + 0.5)))

    def apply(v: Int) raises {src, w, h, n} -> Int:
        var dst = bilinear_resize(src.window(v, 0, w, h), n, 16)
        keep(dst)
        return len(dst) + Int(dst[0]) + Int(dst[len(dst) - 1])

    _measure(label, n, "scalar", max(2, min(4096, 65536 // (16 * n))), apply)


def main() raises:
    header()
    for n in [1, 31, 257, 4097, 65539]:
        _rows(n, 0, 1, "rows-tight")
        _rows(n, 1, 1, "rows-one")
        _rows(n, 31, 1, "rows-pad")
        _rows(n, 257, -1, "rows-reverse")
        _area(n, 0, 1, "area-tight")
        _area(n, 31, 1, "area-pad")
        _area(n, 257, -1, "area-reverse")
        _conv(n, 0, 1, EdgeMode.zero, "conv-zero")
        _conv(n, 31, 1, EdgeMode.clamp, "conv-clamp")
        _conv(n, 257, -1, EdgeMode.zero, "conv-reverse")
        _conv(n, 31, 1, EdgeMode.reflect, "conv-reflect")
    for n in [1, 8, 64, 1024, 16384]:
        _resize(n, n // 2 + 1, 7, 0, 1, "resize-up")
        _resize(n, 2 * n + 1, 33, 31, 1, "resize-down")
        _resize(n, n, 16, 257, -1, "resize-reverse")
