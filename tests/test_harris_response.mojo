from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from std.math import nan, inf
from datastructures import (
    GrayView,
    EdgeMode,
    SobelGradient,
    RasterError,
    harris_response,
)
from image_derivative_model import generated


def _model[w: Int](g: SobelGradient[w], r: Int, k: Float64) -> List[Float64]:
    var cols = g.width()
    var rows = g.height()
    var out = List[Float64](length=cols * rows, fill=0)
    for y in range(r, rows - r):
        for x in range(r, cols - r):
            var a = 0
            var b = 0
            var c = 0
            var n = 0
            for j in range(y - r, y + r + 1):
                for i in range(x - r, x + r + 1):
                    var dx = Int(g.dx()[j * cols + i])
                    var dy = Int(g.dy()[j * cols + i])
                    a += dx * dx
                    b += dx * dy
                    c += dy * dy
                    n += 1
            var trace = Float64(a + c)
            var det = Float64(a) * Float64(c) - Float64(b) * Float64(b)
            out[y * cols + x] = (det - k * trace * trace) / Float64(n * n)
    return out^


def test_boxes() raises:
    for cols in range(36):
        for rows in [0, 1, 2, 7, 10]:
            var stride = cols + 5
            var data = generated(stride * rows + 2)
            var img = GrayView(
                Span(data),
                cols,
                rows,
                offset=1 + stride * max(0, rows - 1),
                stride=-stride,
            )
            for edge in [EdgeMode.zero, EdgeMode.clamp, EdgeMode.reflect]:
                var g = SobelGradient[4](img, edge=edge)
                for r in [0, 1, 2, 3, 4, 8]:
                    for k in [Float64(0), 0.04, 0.25]:
                        var expected = _model(g, r, k)
                        comptime for w in [1, 2, 4, 8, 16]:
                            assert_equal(harris_response[w](g, r, k), expected)


def test_corners_edges_and_plateaus() raises:
    var data = List[UInt8]()
    for y in range(17):
        for x in range(17):
            data.append(UInt8(255 if x >= 8 and y >= 8 else 0))
    var g = SobelGradient(GrayView(Span(data), 17, 17), edge=EdgeMode.clamp)
    var result = harris_response(g)
    assert_true(result[8 * 17 + 8] > 0)
    assert_true(result[13 * 17 + 8] < 0)
    assert_true(result[8 * 17 + 13] < 0)
    assert_equal(result[13 * 17 + 13], 0)
    assert_equal(result[8], 0)
    for v in harris_response(g, 0, 0):
        assert_equal(v, 0)


def test_large_window_sum() raises:
    var data = List[UInt8]()
    for y in range(101):
        for x in range(101):
            data.append(UInt8(255 if x % 4 < 2 else 0))
    var g = SobelGradient(GrayView(Span(data), 101, 101))
    var v = harris_response(g, 49, 0.125)
    var t = Float64(1020 * 1020)
    assert_equal(v[50 * 101 + 50], -0.125 * t * t)
    assert_equal(v, _model(g, 49, 0.125))


def test_invalid_and_oversize() raises:
    for cols in [0, 1, 17]:
        var data = generated(cols * 3)
        var g = SobelGradient(GrayView(Span(data), cols, 3))
        for k in [nan[.float64](), inf[.float64](), -0.001, 0.25001]:
            with assert_raises(error=RasterError.invalid_kernel()):
                _ = harris_response(g, 1, k)
        with assert_raises(error=RasterError.invalid_kernel()):
            _ = harris_response(g, Int.min)
        assert_equal(
            harris_response(g, Int.max), List[Float64](length=cols * 3, fill=0)
        )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
