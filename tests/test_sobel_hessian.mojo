from std.testing import TestSuite, assert_equal
from datastructures import GrayView, EdgeMode, SobelGradient, SobelHessian
from image_derivative_model import generated, derivative, pixels


def test_quadratic_patch() raises:
    var data = List[UInt8]()
    for y in range(-4, 5):
        for x in range(-4, 5):
            data.append(UInt8(50 + x * x + 2 * y * y + x * y))
    var g = SobelGradient[1](GrayView(Span(data), 9, 9))
    var h = SobelHessian[4](g)
    var copy = h.copy()
    data.clear()
    assert_equal(h.width(), 9)
    assert_equal(h.height(), 9)
    for y in range(2, 7):
        for x in range(2, 7):
            var i = y * 9 + x
            assert_equal(copy.dxx()[i], 128)
            assert_equal(h.dxy()[i], 64)
            assert_equal(h.dyy()[i], 256)


def test_all_borders_and_tails() raises:
    for w in range(36):
        for h in [0, 1, 2, 3, 7]:
            var stride = w + 3
            var data = generated(stride * h + 3)
            var img = GrayView(
                Span(data),
                w,
                h,
                offset=1 + stride * max(0, h - 1),
                stride=-stride,
            )
            var original = pixels(img)
            for edge in [EdgeMode.zero, EdgeMode.reflect, EdgeMode.clamp]:
                var dx = derivative[True](original, w, h, edge)
                var dy = derivative[False](original, w, h, edge)
                var xx = derivative[True](dx, w, h, edge)
                var xy = derivative[False](dx, w, h, edge)
                var yy = derivative[False](dy, w, h, edge)
                var g = SobelGradient[8](img, edge=edge)
                comptime for lanes in [1, 2, 4, 8, 16]:
                    var m = SobelHessian[lanes](g)
                    assert_equal(len(m.dxx()), w * h)
                    assert_equal(len(m.dxy()), w * h)
                    assert_equal(len(m.dyy()), w * h)
                    for i in range(w * h):
                        assert_equal(m.dxx()[i], xx[i])
                        assert_equal(m.dxy()[i], xy[i])
                        assert_equal(m.dyy()[i], yy[i])


def test_saddle_and_constant() raises:
    var data = List[UInt8]()
    for y in range(-8, 9):
        for x in range(-8, 9):
            data.append(UInt8(96 + x * x - y * y))
    var image = GrayView(Span(data), 17, 17)
    var saddle = SobelHessian(SobelGradient(image))
    assert_equal(saddle.dxx()[144], 128)
    assert_equal(saddle.dxy()[144], 0)
    assert_equal(saddle.dyy()[144], -128)
    for i in range(len(data)):
        data[i] = 255
    var g = SobelGradient(GrayView(Span(data), 17, 17), edge=EdgeMode.reflect)
    var flat = SobelHessian(g)
    for j in range(len(flat.dxx())):
        assert_equal(flat.dxx()[j], 0)
        assert_equal(flat.dxy()[j], 0)
        assert_equal(flat.dyy()[j], 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
