"""Exact dyadic image maps and inverses with extreme determinants."""

from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import abs, inf, nan, pi, fma, nextafter
from std.memory import bitcast
from datastructures import ImageAffine, RasterError


def test_direction_and_composition() raises:
    var a = ImageAffine(2, 3, -4, 5, 7, 9)
    var b = ImageAffine(1, 2, 3, -1, 20, -7)
    var c = a.then(b)
    var d = b.then(a)
    for i in range(-10, 11):
        for j in range(-10, 11):
            var x = Float64(i) / 8
            var y = Float64(j) / 8
            var u, v = a.map(x, y)
            assert_equal(u, 2 * x - 4 * y + 7)
            assert_equal(v, 3 * x + 5 * y + 9)
            assert_equal(c.map(x, y), b.map(u, v))
            var p, q = b.map(x, y)
            assert_equal(d.map(x, y), a.map(p, q))
    var m = ImageAffine.translation(1, -2).then(ImageAffine.scale(4, 8))
    assert_equal(m.map(2, 4), ImageAffine(4, 0, 0, 8, 4, -16).map(2, 4))
    var right, down = ImageAffine.rotation(Float64(pi) / 2).map(1, 0)
    assert_true(abs(right) < 1e-14)
    assert_equal(down, 1)


def test_inverse() raises:
    for s in [Float64(0.5), -1.0, 2.0, 4.0]:
        var m = ImageAffine(s, 0, 0.5, s, 3, -7)
        var inverse = m.inverse()
        for i in range(-32, 33):
            var u, v = m.map(Float64(i) / 4, Float64(i + 1) / 2)
            assert_equal(
                inverse.map(u, v),
                ImageAffine().map(Float64(i) / 4, Float64(i + 1) / 2),
            )
    var large = bitcast[.float64](UInt64(1823) << 52)
    var small = 1 / large
    for s in [large, small]:
        var back = ImageAffine(s, 0, 0, s, -s, s).inverse()
        assert_equal(back.map(0, 0), ImageAffine().map(1, -1))
        assert_equal(back.map(s, s), ImageAffine().map(2, 0))
    # The rounded determinant is zero, the exact determinant is -2^-104.
    var e = Float64(1) / Float64(1 << 52)
    var near = ImageAffine(1 + e, 1, 1, 1 - e, 0, 0).inverse()
    var x, y = near.map(1, 0)
    assert_equal(x, -(1 - e) / (e * e))
    assert_equal(y, 1 / (e * e))


def test_lane_agreement() raises:
    var affine = ImageAffine(0.3, -0.5, 0.9, 1.3, -2, 7)
    comptime for w in [1, 2, 4, 8, 16]:
        var x = SIMD[.float64, w](0)
        var y = SIMD[.float64, w](0)
        for i in range(w):
            x[i] = Float64(i - 17) / 3
            y[i] = Float64(2 * i + 1) / 7
        var p, q = affine.map_lanes[w](x, y)
        for i in range(w):
            assert_equal(
                p[i],
                fma(Float64(0.3), x[i], fma(Float64(0.9), y[i], Float64(-2))),
            )
            assert_equal(
                q[i],
                fma(Float64(-0.5), x[i], fma(Float64(1.3), y[i], Float64(7))),
            )
            var u, v = affine.map(x[i], y[i])
            assert_equal(p[i], u)
            assert_equal(q[i], v)
        y[w - 1] = inf[.float64]()
        with assert_raises(error=RasterError.arithmetic_failure()):
            _ = affine.map_lanes[w](x, y)


def test_rejections() raises:
    var top = Float64.max_finite
    var tiny = bitcast[.float64](UInt64(1))
    for bad in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises(error=RasterError.arithmetic_failure()):
            _ = ImageAffine(1, 0, 0, bad, 0, 0)
        with assert_raises(error=RasterError.arithmetic_failure()):
            _ = ImageAffine().map(0, bad)
    with assert_raises(error=RasterError.arithmetic_failure()):
        _ = ImageAffine(2, 3, 4, 6, 9, 10).inverse()
    with assert_raises(error=RasterError.arithmetic_failure()):
        _ = ImageAffine.scale(tiny, 1).inverse()
    with assert_raises(error=RasterError.arithmetic_failure()):
        _ = ImageAffine.scale(top, 1).then(ImageAffine.scale(2, 1))
    with assert_raises(error=RasterError.arithmetic_failure()):
        _ = ImageAffine.scale(top, 1).map(2, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
