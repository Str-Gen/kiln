from std.testing import TestSuite, assert_equal
from datastructures import (
    ColorView,
    GrayView,
    PixelOrder,
    rgb_to_gray,
    gray_to_rgb,
)


def test_ramps_and_weight_rounding() raises:
    var data = List[UInt8]()
    var expected = List[UInt8]()
    var triples = List[UInt8]()
    for i in range(256):
        for j in range(256):
            var k = (i * 79 + j * 17) % 256
            data.append(UInt8(i))
            data.append(UInt8(j))
            data.append(UInt8(k))
            var gray = UInt8((i * 4915 + j * 9667 + k * 1802 + 8192) // 16384)
            expected.append(gray)
            for _ in range(3):
                triples.append(gray)
    var rgb = ColorView(Span(data), 256, 256)
    var mono = GrayView(Span(expected), 256, 256)
    assert_equal(rgb_to_gray(rgb), expected)
    assert_equal(gray_to_rgb(mono), triples)
    comptime for w in [1, 2, 4, 8, 16]:
        assert_equal(rgb_to_gray[w](rgb), expected)
        assert_equal(gray_to_rgb[w](mono), triples)


def test_bottom_up_rows_and_partial_groups() raises:
    for n in range(37):
        var pitch = 4 * n + 3
        var pixels = List[UInt8](length=3 * pitch, fill=255)
        var image = ColorView(
            Span(pixels),
            n,
            3,
            order=PixelOrder.bgra,
            stride=-pitch,
            offset=2 * pitch + 1,
        )
        var expected = List[UInt8]()
        for y in range(3):
            var row = image.row(y)
            for i in range(n):
                row[4 * i] = UInt8(3 * i)
                row[4 * i + 1] = UInt8(y * 42)
                row[4 * i + 2] = 255
                row[4 * i + 3] = 128
                var b = (3 * i * 128 + 127) // 255
                var g = (y * 42 * 128 + 127) // 255
                expected.append(
                    UInt8((4915 * 128 + 9667 * g + 1802 * b + 8192) // 16384)
                )
        comptime for w in [1, 2, 4, 8, 16]:
            assert_equal(rgb_to_gray[w](image), expected)
    var empty = List[UInt8]()
    assert_equal(len(rgb_to_gray(ColorView(Span(empty), 0, Int.max))), 0)
    assert_equal(len(gray_to_rgb(GrayView(Span(empty), 0, Int.max))), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
