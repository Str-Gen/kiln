from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    GrayView,
    ColorView,
    PixelOrder,
    RasterError,
    split_rgb,
    interleave_rgb,
)


def test_independent_strides_and_layouts() raises:
    for n in range(36):
        var a = List[UInt8](length=3 * (n + 1), fill=17)
        var b = List[UInt8](length=3 * (n + 2), fill=18)
        var c = List[UInt8](length=3 * (n + 3), fill=19)
        var red = GrayView(Span(a), n, 3, stride=n + 1, offset=1)
        var green = GrayView(Span(b), n, 3, stride=-n - 2, offset=2 * (n + 2))
        var blue = GrayView(Span(c), n, 3, stride=n + 3, offset=3)
        for y in range(3):
            for x in range(n):
                red[x, y] = UInt8(17 + x)
                green[x, y] = UInt8(88 + y)
                blue[x, y] = UInt8(202 - x - y)
        for order in [
            PixelOrder.rgb,
            PixelOrder.bgr,
            PixelOrder.rgba,
            PixelOrder.bgra,
        ]:
            var raw = List[UInt8]()
            var r = List[UInt8]()
            var g = List[UInt8]()
            var b0 = List[UInt8]()
            for y in range(3):
                for x in range(n):
                    var swapped = (
                        order == PixelOrder.bgr or order == PixelOrder.bgra
                    )
                    r.append(red[x, y])
                    g.append(green[x, y])
                    b0.append(blue[x, y])
                    raw.append(blue[x, y] if swapped else red[x, y])
                    raw.append(green[x, y])
                    raw.append(red[x, y] if swapped else blue[x, y])
                    if order == PixelOrder.rgba or order == PixelOrder.bgra:
                        raw.append(255)
            comptime for w in [1, 2, 4, 8, 16]:
                var packed = interleave_rgb[w](red, green, blue, order=order)
                assert_equal(packed, raw)
                var (a1, a2, a3) = split_rgb[w](
                    ColorView(Span(packed), n, 3, order=order)
                )
                packed.clear()
                assert_equal(a1, r)
                assert_equal(a2, g)
                assert_equal(a3, b0)


def test_empty_and_mismatched() raises:
    var data = List[UInt8]()
    var a = GrayView(ImmSpan(data), 0, Int.max)
    var b = GrayView(ImmSpan(data), 0, 2)
    assert_equal(len(interleave_rgb(a, a, a)), 0)
    with assert_raises[RasterError]():
        _ = interleave_rgb(a, b, b)
    with assert_raises[RasterError]():
        _ = interleave_rgb(a, a, b)
    var (r, g, blue) = split_rgb(ColorView(Span(data), 0, Int.max))
    assert_equal(len(r) + len(g) + len(blue), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
