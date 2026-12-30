"""Exact integer tent weights, singleton edges and center-aligned resize."""

from std.testing import TestSuite, assert_equal, assert_true
from std.math import nextafter, inf, nan, abs
from datastructures import GrayView, BilinearGray, bilinear_resize


def test_dyadic_grid() raises:
    for w in [0, 1, 2, 7, 17]:
        for h in [0, 1, 2, 5]:
            var stride = w + 3
            var data = List[UInt8](length=stride * h + 1, fill=87)
            var img = GrayView(
                Span(data),
                w,
                h,
                offset=1 + stride * max(0, h - 1),
                stride=-stride,
            )
            for y in range(h):
                for x in range(w):
                    img[x, y] = UInt8((17 * x + 37 * y + 11 * x * y) % 256)
            for j in range(-10, h * 8 + 9):
                for i in range(-10, w * 8 + 9):
                    var sample = BilinearGray.sample(
                        img, Float64(i) / 8, Float64(j) / 8
                    )
                    var inside = (
                        w > 0 and h > 0 and -8 <= i < 8 * w and -8 <= j < 8 * h
                    )
                    assert_equal(Bool(sample), inside)
                    if inside:
                        var total = 0
                        var u = max(0, min(i, 8 * (w - 1)))
                        var v = max(0, min(j, 8 * (h - 1)))
                        for y in range(h):
                            for x in range(w):
                                total += (
                                    Int(img[x, y])
                                    * max(0, 8 - abs(8 * x - u))
                                    * max(0, 8 - abs(8 * y - v))
                                )
                        assert_equal(sample.value(), Float64(total) / 64)
                        assert_equal(
                            BilinearGray.byte(sample.value()),
                            UInt8((total + 32) // 64),
                        )


def test_resize_agreement() raises:
    var data: List[UInt8] = [255, 0, 10, 57, 90, 35]
    var img = GrayView(Span(data), 3, 2)
    for w in [1, 2, 4, 8, 16]:
        for h in [1, 2, 4, 8]:
            var values = bilinear_resize(img, w, h)
            for y in range(h):
                for x in range(w):
                    var u = (Float64(x) + 0.5) * 3 / Float64(w) - 0.5
                    var v = (Float64(y) + 0.5) * 2 / Float64(h) - 0.5
                    var s = BilinearGray.sample(img, u, v)
                    assert_equal(
                        BilinearGray.byte(s.value()), values[y * w + x]
                    )


def test_clips_and_rounding() raises:
    var data: List[UInt8] = [0, 255, 255, 0]
    var img = GrayView(Span(data), 2, 2)
    assert_equal(BilinearGray.sample(img, 0.5, 0.5).value(), 127.5)
    assert_equal(BilinearGray.sample(img, -1, 1.99).value(), 255)
    assert_equal(BilinearGray.sample(img, 1.5, -1).value(), 255)
    assert_equal(BilinearGray.byte(127.5), 128)
    assert_equal(BilinearGray.byte(nextafter(Float64(0.5), Float64(0))), 0)
    assert_equal(BilinearGray.byte(-1), 0)
    assert_equal(BilinearGray.byte(256), 255)
    assert_equal(BilinearGray.byte(nan[.float64]()), 0)
    assert_equal(BilinearGray.byte(inf[.float64]()), 255)
    for bad in [
        nan[.float64](),
        inf[.float64](),
        -inf[.float64](),
        Float64.max_finite,
        nextafter(Float64(-1), Float64(-2)),
        Float64(2),
    ]:
        assert_true(not BilinearGray.sample(img, bad, 0))
        assert_true(not BilinearGray.sample(img, 0, bad))
    for k in range(1, 1000):
        var x = Float64(k) / 1000
        var y = Float64(1000 - k) / 1000
        var exact = 255 * (x * (1 - y) + (1 - x) * y)
        assert_true(abs(BilinearGray.sample(img, x, y).value() - exact) < 1e-12)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
