"""Ordinary least squares against exact integer normal equations."""

from std.math import abs, inf, isfinite, nan
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import LinearFit, linear_regression


def _near(x: Float64, y: Float64, tol: Float64 = 3e-13) raises:
    assert_true(isfinite(x))
    assert_true(abs(x - y) <= tol * (1 + abs(y)), String(x, " vs ", y))


def test_normal_equations() raises:
    var x: List[Float64] = [-1]
    var y: List[Float64] = [-1]
    var xx = 0
    var yy = 0
    var xy = 0
    var sx = 0
    var sy = 0
    for i in range(129):
        var a = (i * 17 + 2) % 35 - 17
        var b = (i * 13 + i * i * 3) % 41 - 20
        sx += a
        sy += b
        xx += a * a
        yy += b * b
        xy += a * b
        x.append(Float64(a))
        y.append(Float64(b))
        var n = i + 1
        if n < 2:
            continue
        var u = n * xx - sx * sx
        var v = n * yy - sy * sy
        var w = n * xy - sx * sy
        var slope = Float64(w) / Float64(u)
        var intercept = Float64(sy * xx - sx * xy) / Float64(u)
        var r2 = Float64(w * w) / Float64(u * v)
        comptime for width in [1, 2, 4, 8]:
            var line = linear_regression[width](x[1:], y[1:])
            _near(line.slope, slope)
            _near(line.intercept, intercept)
            _near(line.r_squared, r2)
            _near(line.predict(9), slope * 9 + intercept)
            assert_true(line.r_squared >= 0 and line.r_squared <= 1)


def test_offset_and_alias() raises:
    var x = List[Float64]()
    var y = List[Float64]()
    for i in range(35):
        var v = Float64((1 << 48) + i)
        x.append(v)
        y.append(4 - 2 * v)
    var copy = y.copy()
    comptime for w in [1, 2, 4, 8]:
        var fit = linear_regression[w](x, y)
        assert_equal(fit.intercept, 4)
        assert_equal(fit.slope, -2)
        assert_equal(fit.r_squared, 1)
        assert_equal(fit.predict(x[3]), y[3])
        var identity = linear_regression[w](x, x)
        assert_equal(identity.intercept, 0)
        assert_equal(identity.slope, 1)
        assert_equal(identity.r_squared, 1)
    assert_equal(y, copy)


def test_constant_response_and_orthogonal_data() raises:
    var x: List[Float64] = [-2, -1, 0, 1, 2]
    var y: List[Float64] = [4, 1, 0, 1, 4]
    var constant = List[Float64](length=5, fill=Float64.max_finite)
    comptime for w in [1, 2, 4, 8]:
        var line = linear_regression[w](x, y)
        assert_equal(line.intercept, 2)
        assert_equal(line.slope, 0)
        assert_equal(line.r_squared, 0)
        var horizontal = linear_regression[w](x, constant)
        assert_equal(horizontal.predict(1e300), Float64.max_finite)
        assert_equal(horizontal.r_squared, 1)
        assert_equal(horizontal.slope, 0)


def test_scaled_line() raises:
    var tiny: List[Float64] = [-5e-324, 0, 5e-324]
    var z: List[Float64] = [-1e-300, 0, 1e-300]
    var big: List[Float64] = [-Float64.max_finite, 0, Float64.max_finite]
    var half: List[Float64] = [
        -Float64.max_finite / 2,
        0,
        Float64.max_finite / 2,
    ]
    comptime for w in [1, 2, 4, 8]:
        assert_equal(linear_regression[w](big, half).slope, 0.5)
        assert_equal(linear_regression[w](half, big).slope, 2)
        assert_equal(linear_regression[w](tiny, tiny).slope, 1)
        _near(
            linear_regression[w](tiny, z).slope,
            Float64(1e-300) / Float64(5e-324),
        )
        _near(linear_regression[w](big, z).r_squared, 1)
        with assert_raises():
            _ = linear_regression[w](tiny, big)


def test_refine_determinants() raises:
    # A rounded 1/3 slope times a large location loses most of the
    # intercept. The fit should use the original points for both.
    var x = List[Float64]()
    var y = List[Float64]()
    for i in range(19):
        var k = (1 << 50) + i
        x.append(Float64(3 * k - 1))
        y.append(Float64(k))
    var a: List[Float64] = [-1, 0, 1]
    var b: List[Float64] = [1e-200, 1e300, 3e-200]
    var c: List[Float64] = [1, 2]
    var d: List[Float64] = [Float64.max_finite, 0]
    comptime for w in [1, 2, 4, 8]:
        var fit = linear_regression[w](x, y)
        assert_equal(fit.slope, Float64(1) / 3)
        assert_equal(fit.intercept, Float64(1) / 3)
        assert_equal(fit.r_squared, 1)
        var small = linear_regression[w](a, b)
        _near(small.slope / Float64(1e-200), 1)
        _near(small.intercept / Float64(1e300), Float64(1) / 3)
        assert_equal(small.r_squared, 0)
        with assert_raises():
            _ = linear_regression[w](c, d)


def test_invalid_samples() raises:
    var x: List[Float64] = [1, 2]
    var y: List[Float64] = [4, 4]
    with assert_raises():
        _ = linear_regression(y, x)
    with assert_raises():
        _ = linear_regression(x[:1], y)
    with assert_raises():
        _ = linear_regression(x[:1], x[:1])
    with assert_raises():
        _ = linear_regression(x[:0], y[:0])
    var v: List[Float64] = [0, 4]
    var fit = linear_regression(x, v)
    with assert_raises():
        _ = fit.predict(Float64.max_finite)
    for bad in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        y[1] = bad
        with assert_raises():
            _ = linear_regression(x, y)
        with assert_raises():
            _ = linear_regression(y, x)
        with assert_raises():
            _ = fit.predict(bad)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
