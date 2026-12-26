"""Normalized sinc and its derivative at knots, off-grid and near zero."""
from std.math import abs, cos, inf, isfinite, ldexp, nan, nextafter, pi, sin
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    sinc,
    sinc_many,
    sinc_derivative,
    sinc_derivative_many,
    sinc_radians,
    sinc_radians_many,
    SpecialFunctionError,
)


def _near(y: Float64, z: Float64, scale: Float64 = 1) raises:
    assert_true(
        isfinite(y) and abs(y - z) <= 3e-15 * scale + Float64(1e-323),
        String(y, " vs ", z),
    )


def test_knots_and_symmetry() raises:
    assert_equal(sinc(0), Float64(1))
    assert_equal(sinc_radians(-0.0), Float64(1))
    assert_equal(sinc_derivative(-0.0), Float64(0))
    for k in range(1, 2049):
        var x = Float64(k)
        assert_equal(sinc(x), Float64(0))
        assert_equal(sinc(-x), Float64(0))
        var d = Float64(1 if k % 2 == 0 else -1) / x
        assert_equal(sinc_derivative(x), d)
        assert_equal(sinc_derivative(-x), -d)
        var a = x / 64
        _near(sinc(a), sinc(-a))
        _near(sinc_derivative(a), -sinc_derivative(-a))
        _near(sinc_radians(a), sin(a) / a)


def test_removable_singularity() raises:
    var p = Float64(pi)
    for k in range(16, 1023, 17):
        var x = ldexp(Float64(1), -Int32(k))
        var t = p * x
        _near(sinc(x), 1 - t * t / 6)
        var d = -(p * p / 3) * x * (1 - t * t / 10)
        _near(sinc_derivative(x), d, abs(d))
        _near(sinc_radians(x), 1 - x * x / 6)
    assert_equal(sinc_derivative(5e-324), -3 * Float64(5e-324))
    assert_equal(sinc(-5e-324), Float64(1))


def test_half_steps_and_large_inputs() raises:
    var p = Float64(pi)
    for k in range(0, 51):
        var h = ldexp(Float64(1), Int32(k)) + 0.5
        var unit = Float64(-1 if k == 0 else 1)
        var value = unit / (p * h)
        _near(sinc(h), value, 1 / h)
        _near(sinc_derivative(h), -value / h, abs(value / h))
    var top = Float64.max_finite
    assert_equal(sinc(top), Float64(0))
    assert_equal(sinc_derivative(top), 1 / top)
    var odd = Float64(4503599627370497)
    assert_equal(sinc_derivative(odd), -1 / odd)
    for t in [Float64(1e20), Float64(1e200), Float64.max_finite]:
        _near(sinc_radians(t), sin(t) / t, 1 / t)


def test_adjacent_knots() raises:
    var p = Float64(pi)
    for k in range(1, 8193, 7):
        var center = Float64(k)
        for x in [nextafter(center, Float64(0)), nextafter(center, 2 * center)]:
            var y = (x - center) * Float64(1 if k % 2 == 0 else -1) / x
            _near(sinc(x), y, abs(y))
    for i in range(-255, 256):
        var x = Float64(2 * i + 1) / 512
        var value = sin(p * x) / (p * x)
        _near(sinc(x), value)
        if abs(x) >= 0.125:
            _near(sinc_derivative(x), (cos(p * x) - value) / x)


def test_widths_and_tails() raises:
    var a: List[Float64] = [
        inf[.float64](),
        0,
        1.25,
        1.5,
        -1.25,
        -0.5,
        -0.25,
        0.25,
        1e200,
        1e-290,
        -5e-324,
        1e20,
        Float64.max_finite,
        -123.456,
        0.03,
    ]
    comptime for w in [1, 2, 4, 8]:
        for n in range(1, len(a) + 1):
            var x = sinc_many[w](a[1:n])
            var y = sinc_derivative_many[w](a[1:n])
            var z = sinc_radians_many[w](a[1:n])
            assert_equal(len(x), n - 1)
            assert_equal(len(y), n - 1)
            assert_equal(len(z), n - 1)
            for i in range(n - 1):
                var t = a[i + 1]
                var scale = 1 / (1 + abs(t))
                _near(x[i], sinc(t), scale)
                _near(y[i], sinc_derivative(t), scale)
                _near(z[i], sinc_radians(t), scale)


def test_nonfinite() raises:
    var x: List[Float64] = [
        0,
        1,
        -1,
        0.5,
        -0.25,
        0.125,
        nan[.float64](),
        -inf[.float64](),
    ]
    comptime for w in [1, 2, 4, 8]:
        with assert_raises(error=SpecialFunctionError.nonfinite_argument(6)):
            _ = sinc_many[w](x)
        with assert_raises(error=SpecialFunctionError.nonfinite_argument(6)):
            _ = sinc_derivative_many[w](x)
        with assert_raises(error=SpecialFunctionError.nonfinite_argument(6)):
            _ = sinc_radians_many[w](x)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
