"""Modified Akima stencils, endpoint extrapolation and shape limitations."""
from std.math import inf, nan
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import InterpolationError, makima, pchip


def _weight(a: Float64, b: Float64) -> Float64:
    return abs(a - b) + abs(a + b) / 2


def _reference(x: List[Float64], y: List[Float64]) -> List[Float64]:
    var n = len(x)
    var d = List[Float64](length=n + 3, fill=0)
    for i in range(n - 1):
        d[i + 2] = (y[i + 1] - y[i]) / (x[i + 1] - x[i])
    if n == 2:
        return List[Float64](length=2, fill=d[2])
    for i in range(2):
        d[1 - i] = 2 * d[2 - i] - d[3 - i]
        d[n + 1 + i] = 2 * d[n + i] - d[n - 1 + i]
    var out = List[Float64]()
    for i in range(n):
        var a = _weight(d[i + 2], d[i + 3])
        var b = _weight(d[i], d[i + 1])
        out.append((a * d[i + 1] + b * d[i + 2]) / (a + b) if a + b else 0)
    return out^


def test_makima_weights_and_boundaries() raises:
    for n in range(2, 67):
        var x = List[Float64]()
        var y = List[Float64]()
        var t = Float64(-2)
        for i in range(n):
            t += Float64(1 + (i * 29) % 7) / 8
            x.append(t)
            y.append(Float64((i * i * 127) % 53 - 26) / 16)
        var want = _reference(x, y)
        var a: List[Float64] = [0.0, 1.0, 2.0]
        var b: List[Float64] = [11.0]
        a.extend(x.copy())
        b.extend(y.copy())
        comptime for w in [1, 2, 4, 8]:
            var curve = makima[w](Span(a)[3:], Span(b)[1:])
            for i in range(n):
                assert_equal(curve.value(x[i]), y[i])
                assert_true(
                    abs(curve.derivative(x[i]) - want[i])
                    <= 2e-13 * (1 + abs(want[i]))
                )


def test_makima_can_overshoot() raises:
    var x: List[Float64] = [0.0, 1.0, 2.0, 3.0]
    var y: List[Float64] = [0.0, 0.0, 1.0, 1.0]
    var a = makima(x, y)
    var b = pchip(x, y)
    assert_equal(a.derivative(0.0), -0.375)
    assert_equal(a.derivative(1.0), 0.5)
    assert_equal(a.value(0.5), -0.109375)
    assert_equal(a.value(2.5), 1.109375)
    assert_equal(b.value(0.5), 0.0)
    assert_equal(b.value(2.5), 1.0)


def test_makima_affine_and_zero_weights() raises:
    var xs: List[Float64] = [-5.0, -2.0, 0.0, 0.25, 4.0, 5.0, 6.0]
    for m in [-2, 0, 3]:
        var ys = List[Float64]()
        for x in xs:
            ys.append(Float64(m) * x + 7)
        var a = makima(xs, ys)
        for i in range(-80, 97):
            var q = Float64(i) / 16
            assert_true(abs(a.value(q) - (Float64(m) * q + 7)) < 1e-13)
            assert_true(abs(a.derivative(q) - Float64(m)) < 1e-13)


def test_makima_large_small_and_endpoint_overrides() raises:
    var x: List[Float64] = [0.0, 1.0, 2.0, 3.0]
    for scale in [Float64(1e-300), Float64(7e307)]:
        var y: List[Float64] = [0.0, scale, 0.0, scale]
        var c = makima(x, y)
        var unit: List[Float64] = [0.0, 1.0, 0.0, 1.0]
        var expected = _reference(x, unit)
        for i in range(4):
            assert_true(abs(c.derivative(x[i]) / scale - expected[i]) < 1e-13)
        var custom = makima(x, y, left_slope=-1.25, right_slope=0.25)
        assert_equal(custom.derivative(0.0), -1.25)
        assert_equal(custom.derivative(3.0), 0.25)
        assert_equal(custom.derivative(1.0), c.derivative(1.0))


def test_makima_bad_shape_and_data() raises:
    var x: List[Float64] = [0.0, 1.0, 2.0]
    var y: List[Float64] = [2.0, 1.0, 2.0]
    with assert_raises(error=InterpolationError.invalid_shape):
        _ = makima(Span(x)[:2], y)
    with assert_raises(error=InterpolationError.nonfinite_data):
        _ = makima(x, y, left_slope=nan[.float64]())
    with assert_raises(error=InterpolationError.nonfinite_argument):
        _ = makima(x, y).value(inf[.float64]())
    x[1] = x[0]
    with assert_raises(error=InterpolationError.invalid_axis):
        _ = makima(x, y)


def test_makima_mixed_exponents_keep_small_tangents() raises:
    var x = List[Float64]()
    var y: List[Float64] = [-1e300, 0.0, 1e-300, 3e-300, 6e-300]
    var edge: List[Float64] = [0.0, 1e-300, 2e-300, 1e300, 1e300]
    for i in range(13):
        x.append(Float64(i))
        if i >= 5:
            y.append(6e-300)
            edge.append(1e300)
    # The left outer secant dominates the modified weight on the
    # right central secant. The latter is only 2e-300.
    comptime for w in [1, 2, 4, 8]:
        var a = makima[w](x, y)
        assert_true(abs(a.derivative(2.0) / 1e-300 - 2) < 1e-13)
        var b = makima[w](x, edge)
        # The first endpoint depends only on the first two secants.
        assert_true(abs(b.derivative(0.0) / 1e-300 - 1) < 1e-13)
        assert_true(abs(b.derivative(1.0) / 1e-300 - 1) < 1e-13)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
