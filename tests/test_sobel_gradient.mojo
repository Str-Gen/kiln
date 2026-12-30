from std.testing import TestSuite, assert_equal
from datastructures import (
    SobelGradient,
    GrayView,
    EdgeMode,
    separable_convolution,
)
from image_derivative_model import generated, derivative, pixels


def _check(image: GrayView[_], edge: EdgeMode) raises:
    var w = image.width()
    var h = image.height()
    var values = pixels(image)
    var dx = derivative[True](values, w, h, edge)
    var dy = derivative[False](values, w, h, edge)
    var d: List[Float64] = [1, 0, -1]
    var s: List[Float64] = [1, 2, 1]
    var legacy_x = separable_convolution(image, d, s, edge=edge)
    var legacy_y = separable_convolution(image, s, d, edge=edge)
    comptime for lanes in [1, 2, 4, 8, 16]:
        var g = SobelGradient[lanes](image, edge=edge)
        assert_equal(g.width(), w)
        assert_equal(g.height(), h)
        assert_equal(len(g.dx()), w * h)
        assert_equal(len(g.dy()), w * h)
        for i in range(w * h):
            assert_equal(g.dx()[i], dx[i])
            assert_equal(g.dy()[i], dy[i])
            assert_equal(Float64(g.dx()[i]), legacy_x[i])
            assert_equal(Float64(g.dy()[i]), legacy_y[i])


def test_ramp_and_owned_snapshot() raises:
    var data = List[UInt8]()
    for y in range(7):
        for x in range(13):
            data.append(UInt8(70 + 3 * x - 5 * y))
    var g = SobelGradient(GrayView(Span(data), 13, 7))
    var snapshot = g.copy()
    data.clear()
    for y in range(1, 6):
        for x in range(1, 12):
            assert_equal(g.dx()[y * 13 + x], 24)
            assert_equal(snapshot.dy()[y * 13 + x], -40)


def test_padded_reversed_and_short_rows() raises:
    for w in range(36):
        for h in [0, 1, 2, 3, 7]:
            var stride = w + 5
            var data = generated(8 + stride * h)
            var original = data.copy()
            for edge in [EdgeMode.zero, EdgeMode.clamp, EdgeMode.reflect]:
                _check(
                    GrayView(Span(data), w, h, offset=3, stride=stride), edge
                )
                _check(
                    GrayView(
                        Span(data),
                        w,
                        h,
                        offset=3 + stride * max(0, h - 1),
                        stride=-stride,
                    ),
                    edge,
                )
            assert_equal(data, original)


def test_extreme_contrast_and_empty_view() raises:
    var data: List[UInt8] = [0, 0, 255, 0, 0, 255, 0, 0, 255]
    var g = SobelGradient[1](GrayView(Span(data), 3, 3))
    assert_equal(g.dx()[4], 1020)
    assert_equal(g.dy()[4], 0)
    var e = SobelGradient(GrayView(Span(data), 0, Int.max))
    assert_equal(e.height(), Int.max)
    assert_equal(len(e.dx()), 0)
    assert_equal(len(e.dy()), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
