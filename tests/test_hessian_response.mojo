from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    GrayView,
    EdgeMode,
    SobelGradient,
    SobelHessian,
    RasterError,
    hessian_response,
)
from image_derivative_model import generated


def _model[w: Int](m: SobelHessian[w], r: Int) -> List[Float64]:
    var cols = m.width()
    var rows = m.height()
    var out = List[Float64](length=cols * rows, fill=0)
    for y in range(r, rows - r):
        for x in range(r, cols - r):
            var a = 0
            var b = 0
            var c = 0
            var count = 0
            for j in range(y - r, y + r + 1):
                for i in range(x - r, x + r + 1):
                    var k = j * cols + i
                    a += Int(m.dxx()[k])
                    b += Int(m.dxy()[k])
                    c += Int(m.dyy()[k])
                    count += 1
            out[y * cols + x] = Float64(a * c - b * b) / Float64(count * count)
    return out^


def test_boxes() raises:
    for cols in range(36):
        for rows in [0, 1, 2, 7, 10]:
            var data = generated(cols * rows + 2)
            var img = GrayView(Span(data), cols, rows, offset=1)
            for edge in [EdgeMode.zero, EdgeMode.clamp, EdgeMode.reflect]:
                var h = SobelHessian[4](SobelGradient(img, edge=edge))
                for r in [0, 1, 2, 3, 4, 8]:
                    var expected = _model(h, r)
                    comptime for w in [1, 2, 4, 8, 16]:
                        assert_equal(hessian_response[w](h, r), expected)


def test_quadratic_average_and_singular() raises:
    for d in [-1, 0, 1]:
        var data = List[UInt8]()
        for y in range(-6, 7):
            for x in range(-6, 7):
                data.append(UInt8(100 + x * x + d * y * y))
        var h = SobelHessian(SobelGradient(GrayView(Span(data), 13, 13)))
        assert_equal(hessian_response(h)[84], Float64(16384 * d))
        for r in range(5):
            var values = hessian_response(h, r)
            assert_equal(values[84], Float64(16384 * d))
            if r:
                assert_equal(values[0], 0)


def test_invalid_and_oversize() raises:
    for cols in [0, 1, 17]:
        var data = generated(cols * 3)
        var h = SobelHessian(SobelGradient(GrayView(Span(data), cols, 3)))
        for r in [Int.min, -1]:
            with assert_raises(error=RasterError.invalid_kernel()):
                _ = hessian_response(h, r)
        assert_equal(
            hessian_response(h, Int.max), List[Float64](length=cols * 3, fill=0)
        )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
