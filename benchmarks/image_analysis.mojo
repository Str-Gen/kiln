"""Verified byte image transforms on strided source windows."""

from std.sys import simd_width_of
from std.benchmark import keep
from std.testing import assert_equal
from std.time import perf_counter_ns
from datastructures import (
    squared_distance_transform,
    gray_erosion,
    gray_dilation,
    otsu_threshold,
    binary_threshold,
    GrayView,
    equalize_histogram,
)
from datastructures.bounds import upper_bound
from timing import header, report


def _bytes(count: Int, kind: Int) -> List[UInt8]:
    var data = List[UInt8](capacity=count)
    for i in range(count):
        var b = (17 * i + 5 * kind + 3) % 251
        data.append(
            UInt8(17 if kind == 1 else ((b % 4) * 85 if kind == 2 else b))
        )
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


def _score(pixels: List[UInt8]) -> Int:
    keep(pixels)
    return len(pixels) + Int(pixels[0]) + Int(pixels[len(pixels) - 1])


def _equalize(n: Int, pad: Int, sign: Int, kind: Int, label: StringSpan) raises:
    var pitch = (n + 1 + pad) * sign
    var offset = 3 + (15 * (n + 1 + pad) if sign < 0 else 0)
    var data = _bytes(7 + 16 * (n + 1 + pad), kind)
    var src = GrayView(Span(data), n + 1, 16, stride=pitch, offset=offset)
    for v in range(2):
        var actual = equalize_histogram(src.window(v, 0, n, 16))
        assert_equal(len(actual), 16 * n)
        var ordered = List[UInt8]()
        for y in range(16):
            var p = offset + pitch * y + v
            ordered.extend(data[p : p + n])
        sort(ordered)
        for y in range(16):
            for x in range(n):
                var rank = upper_bound(
                    ordered, data[offset + pitch * y + v + x]
                )
                assert_equal(actual[y * n + x], UInt8(255 * rank // (16 * n)))

    def apply(v: Int) raises {src, n} -> Int:
        return _score(equalize_histogram(src.window(v, 0, n, 16)))

    _measure(label, n, "scalar", max(2, min(512, 262144 // (16 * n))), apply)


def _masks(n: Int, pad: Int, sign: Int, kind: Int, label: StringSpan) raises:
    var pitch = (n + 1 + pad) * sign
    var offset = 3 + (15 * (n + 1 + pad) if sign < 0 else 0)
    var data = _bytes(7 + 16 * (n + 1 + pad), kind)
    var src = GrayView(Span(data), n + 1, 16, stride=pitch, offset=offset)
    for v in range(2):
        var img = src.window(v, 0, n, 16)
        var mask = binary_threshold(img, 127)
        assert_equal(binary_threshold[simd_width_of[UInt8]()](img, 127), mask)
        assert_equal(len(mask), 16 * n)
        for y in range(16):
            for x in range(n):
                var p = data[offset + y * pitch + v + x]
                assert_equal(mask[y * n + x], UInt8(255 if p > 127 else 0))

    def apply(v: Int) raises {src, n} -> Int:
        return _score(binary_threshold(src.window(v, 0, n, 16), 127))

    def blocked(v: Int) raises {src, n} -> Int:
        return _score(
            binary_threshold[simd_width_of[UInt8]()](
                src.window(v, 0, n, 16), 127
            )
        )

    var turns = max(2, min(4096, 524288 // (16 * n)))
    _measure(label, n, "scalar", turns, apply)
    _measure(label, n, "simd", turns, blocked)


def _automatic(n: Int) raises:
    var pitch = n + 32
    var data = _bytes(7 + 16 * pitch, 0)
    for i in range(len(data)):
        data[i] = UInt8(17 if i % 7 < 3 else 231)
    var src = GrayView(Span(data), n + 1, 16, stride=pitch, offset=3)
    for v in range(2):
        var img = src.window(v, 0, n, 16)
        var cut = otsu_threshold(img).value()
        assert_equal(cut, UInt8(17))
        var out_values = binary_threshold(img, cut)
        for y in range(16):
            for x in range(n):
                var p = 3 + y * pitch + x + v
                assert_equal(
                    out_values[y * n + x], UInt8(0 if p % 7 < 3 else 255)
                )

    def choose(v: Int) raises {src, n} -> Int:
        var cut = otsu_threshold(src.window(v, 0, n, 16)).value()
        keep(cut)
        return Int(cut)

    def complete(v: Int) raises {src, n} -> Int:
        var img = src.window(v, 0, n, 16)
        return _score(binary_threshold(img, otsu_threshold(img).value()))

    var turns = max(2, min(512, 262144 // (16 * n)))
    _measure("cut-two", n, "choose", turns, choose)
    _measure("otsu-two", n, "scalar", turns, complete)


def _morph(
    n: Int,
    pad: Int,
    sign: Int,
    kw: Int,
    kh: Int,
    low_label: StringSpan,
    high_label: StringSpan,
) raises:
    var pitch = (n + 1 + pad) * sign
    var offset = 3 + (15 * (n + 1 + pad) if sign < 0 else 0)
    var data = _bytes(7 + 16 * (n + 1 + pad), 0)
    var src = GrayView(Span(data), n + 1, 16, stride=pitch, offset=offset)
    for v in range(2):
        var img = src.window(v, 0, n, 16)
        var low = gray_erosion(img, kw, kh)
        var high = gray_dilation(img, kw, kh)
        assert_equal(len(low), 16 * n)
        assert_equal(len(high), 16 * n)
        for y in range(16):
            for x in range(n):
                var a = UInt8(255)
                var b = UInt8(0)
                for j in range(max(0, y - kh // 2), min(16, y - kh // 2 + kh)):
                    for i in range(
                        max(0, x - kw // 2), min(n, x - kw // 2 + kw)
                    ):
                        var p = data[offset + j * pitch + v + i]
                        a = min(a, p)
                        b = max(b, p)
                assert_equal(low[y * n + x], a)
                assert_equal(high[y * n + x], b)

    def erode(v: Int) raises {src, n, kw, kh} -> Int:
        return _score(gray_erosion(src.window(v, 0, n, 16), kw, kh))

    def dilate(v: Int) raises {src, n, kw, kh} -> Int:
        return _score(gray_dilation(src.window(v, 0, n, 16), kw, kh))

    var turns = max(2, min(512, 32768 // (16 * n)))
    _measure(low_label, n, "scalar", turns, erode)
    _measure(high_label, n, "scalar", turns, dilate)


def _distance(n: Int, pad: Int, sign: Int, kind: Int, label: StringSpan) raises:
    var pitch = (n + pad) * sign
    var offset = 3 + (15 * (n + pad) if sign < 0 else 0)
    var inputs = List[List[UInt8]]()
    for v in range(2):
        var bytes = List[UInt8](length=7 + 16 * (n + pad), fill=255)
        for y in range(16):
            for x in range(n):
                var seed = x == v * (n - 1) and y == 15 * v
                if kind == 1:
                    seed = x % 7 == 0 and (y + v) % 5 == 0
                elif kind == 2:
                    seed = (x + y + v) % 2 == 0
                bytes[offset + y * pitch + x] = UInt8(255 if seed else 0)
        var img = GrayView(Span(bytes), n, 16, offset=offset, stride=pitch)
        var dist = squared_distance_transform(img)
        assert_equal(len(dist), 16 * n)
        for y in range(16):
            for x in range(n):
                var a = x - v * (n - 1)
                var b = y - 15 * v
                var expected = a * a + b * b
                if kind == 1:
                    # Each axis contains a seed coordinate within one period.
                    var nearest = Int.max
                    for i in range(max(0, x - 6), min(n, x + 7)):
                        if i % 7 == 0:
                            nearest = min(nearest, (x - i) * (x - i))
                    var vertical = Int.max
                    for j in range(16):
                        if (j + v) % 5 == 0:
                            vertical = min(vertical, (y - j) * (y - j))
                    expected = nearest + vertical
                elif kind == 2:
                    expected = (x + y + v) % 2
                assert_equal(dist[y * n + x], expected)
        inputs.append(bytes^)

    def apply(v: Int) raises {inputs, offset, pitch, n} -> Int:
        var src = GrayView(Span(inputs[v]), n, 16, stride=pitch, offset=offset)
        var dist = squared_distance_transform(src)
        keep(dist)
        return len(dist) + dist[0] + dist[len(dist) - 1]

    _measure(label, n, "scalar", max(2, min(512, 131072 // (16 * n))), apply)


def main() raises:
    header()
    for n in [1, 16, 128, 1024, 16384]:
        _equalize(n, 0, 1, 0, "equalize-ramp")
        _equalize(n, 31, 1, 1, "equalize-flat")
        _equalize(n, 257, -1, 2, "equalize-four")
        _masks(n, 0, 1, 0, "mask-ramp")
        _masks(n, 31, 1, 1, "mask-flat")
        _masks(n, 257, -1, 2, "mask-four")
        _automatic(n)
    for n in [31, 32, 33, 63, 64, 65, 257, 4097]:
        _masks(n, 0, 1, 0, "mask-ramp")
        _masks(n, 31, 1, 1, "mask-flat")
        _masks(n, 257, -1, 2, "mask-four")
    for n in [1, 16, 128, 1024, 16384]:
        _morph(n, 0, 1, 3, 3, "morph-low3", "morph-high3")
        _morph(n, 31, 1, 7, 7, "morph-low7", "morph-high7")
        _morph(n, 257, -1, 31, 3, "morph-row-min", "morph-row-max")
        _distance(n, 0, 1, 0, "distance-single")
        _distance(n, 31, 1, 1, "distance-grid")
        _distance(n, 257, -1, 2, "distance-checker")
