from std.testing import TestSuite, assert_equal
from datastructures import (
    PixelOrder,
    ColorView,
    RGBA8,
    convert_color,
    split_rgb,
)


def test_all_alpha_products() raises:
    var input = List[UInt8]()
    var expected = List[UInt8]()
    for alpha in range(256):
        for v in range(256):
            input.append(UInt8(v))
            input.append(UInt8(255 - v))
            input.append(255)
            input.append(UInt8(alpha))
            expected.append(UInt8(alpha))
            expected.append(UInt8(((255 - v) * alpha + 127) // 255))
            expected.append(UInt8((v * alpha + 127) // 255))
    var image = ColorView(Span(input), 256, 256, order=PixelOrder.rgba)
    comptime for w in [1, 2, 4, 8, 16]:
        assert_equal(convert_color[w](image, PixelOrder.bgr), expected)
        assert_equal(convert_color[w](image, PixelOrder.rgba), input)


def test_every_layout_and_tail() raises:
    for src in [
        PixelOrder.rgb,
        PixelOrder.bgr,
        PixelOrder.rgba,
        PixelOrder.bgra,
    ]:
        var src_alpha = src == PixelOrder.rgba or src == PixelOrder.bgra
        for n in range(36):
            var pitch = n * 4 + 7
            var data = List[UInt8](length=pitch * 3, fill=133)
            var image = ColorView(
                Span(data), n, 3, order=src, stride=-pitch, offset=pitch * 2 + 1
            )
            for y in range(3):
                for x in range(n):
                    image.set_pixel(
                        x,
                        y,
                        RGBA8(
                            UInt8(3 * x), UInt8(17 * y), 215, UInt8(7 * x + y)
                        ),
                    )
            for dst in [
                PixelOrder.rgb,
                PixelOrder.bgr,
                PixelOrder.rgba,
                PixelOrder.bgra,
            ]:
                var dst_alpha = dst == PixelOrder.rgba or dst == PixelOrder.bgra
                var bgr = dst == PixelOrder.bgra or dst == PixelOrder.bgr
                var expected = List[UInt8]()
                for y in range(3):
                    for x in range(n):
                        var alpha = 7 * x + y if src_alpha else 255
                        var mul = 255 if dst_alpha else alpha
                        var red = UInt8((3 * x * mul + 127) // 255)
                        var blue = UInt8((215 * mul + 127) // 255)
                        expected.append(blue if bgr else red)
                        expected.append(UInt8((17 * y * mul + 127) // 255))
                        expected.append(red if bgr else blue)
                        if dst_alpha:
                            expected.append(UInt8(alpha))
                comptime for w in [1, 2, 4, 8, 16]:
                    assert_equal(convert_color[w](image, dst), expected)
            var (red, green, blue) = split_rgb[8](image)
            for i in range(len(red)):
                assert_equal(red[i], UInt8(3 * (i % n)))
                assert_equal(green[i], UInt8(17 * (i // n)))
                assert_equal(blue[i], 215)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
