"""Interleaved color, straight alpha and independent planes."""
from std.benchmark import keep
from std.collections import ImmSpan
from datastructures import (
    GrayView,
    PixelOrder,
    rgb_to_gray,
    gray_to_rgb,
    split_rgb,
    interleave_rgb,
    convert_color,
)
from color_inputs import color_bytes, bottom_up
from value_timing import header, measure


def _score(data: List[UInt8]) -> UInt64:
    keep(data)
    return (
        UInt64(len(data))
        + UInt64(data[0])
        + 3 * UInt64(data[len(data) // 2])
        + 7 * UInt64(data[len(data) - 1])
    )


def _colors[w: Int](n: Int) raises:
    var source = color_bytes(n, 3)
    var rgba = color_bytes(n, 4)
    var image = bottom_up(ImmSpan(source), n, PixelOrder.rgb)
    var alpha = bottom_up(ImmSpan(rgba), n, PixelOrder.bgra)
    var (red, green, blue) = split_rgb(image)
    var r = GrayView(ImmSpan(red), n, 4)
    var g = GrayView(ImmSpan(green), n, 4)
    var b = GrayView(ImmSpan(blue), n, 4)

    def gray() raises {image} -> UInt64:
        return _score(rgb_to_gray[w](image))

    def triple() raises {r} -> UInt64:
        return _score(gray_to_rgb[w](r))

    def planes() raises {image} -> UInt64:
        var (p, q, s) = split_rgb[w](image)
        return _score(p) + 3 * _score(q) + 5 * _score(s)

    def pack() raises {r, g, b} -> UInt64:
        return _score(interleave_rgb[w](r, g, b))

    def opaque() raises {image} -> UInt64:
        return _score(convert_color[w](image, PixelOrder.rgba))

    def flatten() raises {alpha} -> UInt64:
        return _score(convert_color[w](alpha, PixelOrder.rgb))

    def alpha_gray() raises {alpha} -> UInt64:
        return _score(rgb_to_gray[w](alpha))

    for sample in range(-2, 7):
        measure(0, n, w, sample, gray)
        measure(1, n, w, sample, triple)
        measure(2, n, w, sample, planes)
        measure(3, n, w, sample, pack)
        measure(4, n, w, sample, opaque)
        measure(5, n, w, sample, flatten)
        measure(6, n, w, sample, alpha_gray)


def main() raises:
    header()
    for n in [19, 257, 2053]:
        comptime for w in [1, 2, 4, 8, 16]:
            _colors[w](n)
