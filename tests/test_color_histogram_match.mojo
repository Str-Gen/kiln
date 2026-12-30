"""Compare packed color matching with independent scalar gray planes."""

from std.testing import TestSuite, assert_equal, assert_raises
from std.collections import ImmSpan
from datastructures import (
    GrayView,
    ColorView,
    PixelOrder,
    ImageError,
    match_color_histogram,
    match_histogram,
    split_rgb,
)


def _plane(a: List[UInt8], b: List[UInt8]) raises -> List[UInt8]:
    return match_histogram(
        GrayView(Span(a), len(a), 1), GrayView(Span(b), len(b), 1)
    )


def _expected(a: ColorView[_], b: ColorView[_]) raises -> List[UInt8]:
    var (ar, ag, ab) = split_rgb[1](a)
    var (br, bg, bb) = split_rgb[1](b)
    var r = _plane(ar, br)
    var g = _plane(ag, bg)
    var blue = _plane(ab, bb)
    var reverse = a.order() == PixelOrder.bgr or a.order() == PixelOrder.bgra
    var outp = List[UInt8]()
    for i in range(len(r)):
        outp.append(blue[i] if reverse else r[i])
        outp.append(g[i])
        outp.append(r[i] if reverse else blue[i])
        if a.order().channels() == 4:
            outp.append(a[i % a.width(), i // a.width()].alpha)
    return outp^


def _data(n: Int, seed: Int) -> List[UInt8]:
    var outp = List[UInt8](capacity=n)
    var u = UInt64(seed)
    for _ in range(n):
        u = u * 6364136223846793005 + 1442695040888963407
        outp.append(UInt8(u >> 32))
    return outp^


def test_all_layout_pairs_and_row_tails() raises:
    var orders = [
        PixelOrder.rgb,
        PixelOrder.bgr,
        PixelOrder.rgba,
        PixelOrder.bgra,
    ]
    for src in orders:
        for dst in orders:
            var other = _data(104, 101)
            var b = ColorView(
                ImmSpan(other), 7, 3, order=dst, stride=34, offset=3
            )
            for w in range(1, 35):
                var pitch = src.channels() * w + 3
                var pixels = _data(3 * pitch, w + 201)
                var saved = pixels.copy()
                var a = ColorView(
                    Span(pixels),
                    w,
                    3,
                    order=src,
                    stride=-pitch,
                    offset=1 + 2 * pitch,
                )
                var expected = _expected(a, b)
                comptime for width in [1, 2, 4, 8, 16]:
                    assert_equal(match_color_histogram[width](a, b), expected)
                assert_equal(pixels, saved)
            assert_equal(other, _data(104, 101))


def test_alpha_is_independent_and_result_owned() raises:
    var a: List[UInt8] = [8, 14, 250, 0, 6, 9, 130, 17]
    var b: List[UInt8] = [16, 4, 81, 255, 1, 3, 98, 0]
    var src = ColorView(Span(a), 2, 1, order=PixelOrder.bgra)
    var dst = ColorView(Span(b), 1, 2, order=PixelOrder.rgba)
    var result = match_color_histogram[2](src, dst)
    var want: List[UInt8] = [98, 4, 16, 0, 81, 3, 1, 17]
    assert_equal(result, want)
    b[3] = 0
    b[7] = 255
    assert_equal(match_color_histogram(src, dst), want)
    a.clear()
    b.clear()
    assert_equal(result, want)


def test_self_match_is_exact_with_transparent_pixels() raises:
    var a = _data(1024, 111)
    for i in range(256):
        a[4 * i + 3] = UInt8(i)
    var src = ColorView(Span(a), 32, 8, order=PixelOrder.rgba)
    comptime for w in [1, 2, 4, 8, 16]:
        assert_equal(match_color_histogram[w](src, src), a)


def test_empty_and_constant() raises:
    var empty = List[UInt8]()
    var none = ColorView(Span(empty), 0, Int.max)
    var data: List[UInt8] = [1, 2, 3, 5, 4, 0]
    var src = ColorView(Span(data), 1, 2, order=PixelOrder.bgr)
    var b: List[UInt8] = [60, 70, 80, 0]
    var dst = ColorView(Span(b), 1, 1, order=PixelOrder.rgba)
    var expected: List[UInt8] = [80, 70, 60, 80, 70, 60]
    assert_equal(match_color_histogram(src, dst), expected)
    assert_equal(len(match_color_histogram(none, none)), 0)
    assert_equal(len(match_color_histogram(none, dst)), 0)
    with assert_raises(error=ImageError.invalid_histogram()):
        _ = match_color_histogram(src, none)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
