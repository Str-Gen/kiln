from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import ColorView, PixelOrder, RGBA8, RasterError


def test_padded_reversed_and_mutable() raises:
    for order in [
        PixelOrder.rgb,
        PixelOrder.bgr,
        PixelOrder.rgba,
        PixelOrder.bgra,
    ]:
        var blue = order == PixelOrder.bgr or order == PixelOrder.bgra
        var n = 4 if order == PixelOrder.rgba or order == PixelOrder.bgra else 3
        for w in range(7):
            for h in range(6):
                for sign in [-1, 1]:
                    var pitch = (w * n + 5) * sign
                    var start = 3 - (h - 1) * pitch if sign < 0 and h else 3
                    var data = List[UInt8](length=(w * n + 5) * h + 8, fill=239)
                    var expected = data.copy()
                    var image = ColorView(
                        Span(data),
                        w,
                        h,
                        order=order,
                        stride=pitch,
                        offset=start,
                    )
                    assert_equal(image.width(), w)
                    assert_equal(image.height(), h)
                    assert_equal(image.stride(), pitch if w and h > 1 else 0)
                    assert_equal(image.order(), order)
                    for y in range(h):
                        assert_equal(len(image.row(y)), n * w)
                        for x in range(w):
                            var c = RGBA8(
                                UInt8(10 + x),
                                UInt8(20 + y),
                                UInt8(30 + x + y),
                                UInt8(40 + x * y),
                            )
                            image.window(x, y, 1, 1).set_pixel(0, 0, c)
                            var j = start + y * pitch + x * n
                            expected[j] = c.blue if blue else c.red
                            expected[j + 1] = c.green
                            expected[j + 2] = c.red if blue else c.blue
                            if n == 4:
                                expected[j + 3] = c.alpha
                            var p = image[x, y]
                            assert_equal(p.red, c.red)
                            assert_equal(p.blue, c.blue)
                            assert_equal(p.green, c.green)
                            assert_equal(
                                p.alpha, c.alpha if n == 4 else UInt8(255)
                            )
                    var empty = image.window(w, h, 0, 0)
                    assert_equal(empty.stride(), 0)
                    assert_equal(data, expected)


def test_invalid_layouts_and_pixels() raises:
    var buf = List[UInt8](length=12, fill=0)
    var span = Span(buf)
    for w in [-1, Int.max, Int.max // 3 + 1]:
        with assert_raises[RasterError]():
            _ = ColorView(span, w, 0)
    for step in [0, 5, -1, Int.min, Int.max]:
        with assert_raises[RasterError]():
            _ = ColorView(span, 2, 2, stride=step)
    with assert_raises[RasterError]():
        _ = ColorView(span, 2, 2, offset=1)
    with assert_raises[RasterError]():
        _ = ColorView(span, 2, 2, order=PixelOrder.rgba)
    var view = ColorView(span, 2, 2)
    for i in [-1, 2, Int.max]:
        with assert_raises[RasterError]():
            _ = view[i, 0]
        with assert_raises[RasterError]():
            view.set_pixel(0, i, RGBA8(1, 2, 3))
        with assert_raises[RasterError]():
            _ = view.row(i)
        with assert_raises[RasterError]():
            _ = view.window(0, i, 1, 1)
    view.row(1)[0] = 42
    var read = ColorView(ImmSpan(buf), 2, 2)
    assert_equal(read[0, 1].red, 42)
    assert_equal(read[1, 0].green, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
