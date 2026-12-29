"""Quadratic splines with independent truncated-power fixtures."""

from std.math import inf, nan, nextafter
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    InterpolationError as Failure,
    UniformQuadraticSpline as Spline,
)


def near(a: Float64, b: Float64) raises:
    assert_true(abs(a - b) <= 5e-12 * max(Float64(1), abs(b)))


def test_quadratic_on_all_boundary_modes() raises:
    for n in [3, 4, 9, 33]:
        var y = List[Float64]()
        for i in range(n):
            var x = -2 + Float64(i) / 4
            y.append(1 - 2 * x + x * x)
        for mask in range(4):
            var left: Optional[Float64] = None
            var right: Optional[Float64] = None
            if mask & 1:
                left = Float64(-6)
            if mask & 2:
                right = -6 + Float64(n - 1) / 2
            var s = Spline(y, 0.25, -2, left, right)
            for i in range(16 * (n - 1) + 1):
                var x = -2 + Float64(i) / 64
                near(s.value(x), 1 - 2 * x + x * x)
                near(s.derivative(x), 2 * x - 2)
                if i % 16 == 0:
                    assert_equal(s.value(x), y[i // 16])


def _model(t: Float64, n: Int) -> Tuple[Float64, Float64]:
    var y = 2 - t + t * t / 16
    var d = -1 + t / 8
    for j in range(n - 1):
        var u = max(t - Float64(j) - 0.5, Float64(0))
        var c = Float64((17 * j + 3) % 13 - 6) / 4
        y += c * u * u
        d += 2 * c * u
    return y, d


def test_piecewise_model() raises:
    for n in [3, 4, 7, 12, 65]:
        var y = List[Float64]()
        for i in range(n):
            y.append(_model(Float64(i), n)[0])
        var left = _model(0, n)[1] / 2
        var right = _model(Float64(n - 1), n)[1] / 2
        var s = Spline(y, 2, -5, left, right)
        for i in range(32 * (n - 1) + 1):
            var t = Float64(i) / 32
            var a, b = _model(t, n)
            near(s.value(2 * t - 5), a)
            near(s.derivative(2 * t - 5), b / 2)


def test_ownership_grid_and_endpoints() raises:
    var y: List[Float64] = [0, -0.0, 1, 2, 4, 0]
    var s = Spline(y[1:5], 0.1, -0.25, Float64(3), Float64(2))
    var copy = s.copy()
    y[2] = 123
    assert_equal(
        bitcast[.uint64](s.value(-0.25)), bitcast[.uint64](Float64(-0.0))
    )
    assert_equal(s.derivative(-0.25), 3)
    var end = Float64(3).fma(0.1, -0.25)
    assert_equal(s.derivative(end), 2)
    assert_equal(copy.value(Float64(1).fma(0.1, -0.25)), 1)
    assert_equal(copy.value(end), 4)
    for x in [nextafter(Float64(-0.25), -1), nextafter(end, 1)]:
        with assert_raises(error=Failure.out_of_domain):
            _ = s.derivative(x)
        with assert_raises(error=Failure.out_of_domain):
            _ = copy.value(x)
    var shifted = Spline(y, 3, 1e16)
    for i in range(len(y)):
        assert_equal(shifted.value(Float64(i).fma(3, 1e16)), y[i])


def test_exponent_extremes() raises:
    var big = Float64.max_finite
    var tiny = bitcast[.float64](UInt64(1))
    var constant: List[Float64] = [big, big, big]
    var flat = Spline(constant)
    assert_equal(flat.value(0.125), big)
    assert_equal(flat.derivative(1.5), 0)
    var small: List[Float64] = [-tiny, 0, tiny]
    var line = Spline(small, tiny)
    assert_equal(line.derivative(tiny), 1)
    var large: List[Float64] = [-big, 0, big]
    var wide = Spline(large, 0.25)
    near(wide.value(0.125) / big, -0.5)
    with assert_raises(error=Failure.arithmetic_failure):
        _ = wide.derivative(0.25)
    var z: List[Float64] = [0, 0, 0]
    var steep = Spline(z, 8, 0, big)
    assert_equal(steep.derivative(0), big)
    var mixed: List[Float64] = [big, 0, tiny]
    with assert_raises(error=Failure.arithmetic_failure):
        _ = Spline(mixed)


def test_invalid_inputs() raises:
    var y: List[Float64] = [1, 2, 3]
    for n in range(3):
        with assert_raises(error=Failure.invalid_shape):
            _ = Spline(y[:n])
    for h in [Float64(0), -1, inf[.float64](), nan[.float64]()]:
        with assert_raises(error=Failure.invalid_axis):
            _ = Spline(y, h)
    with assert_raises(error=Failure.invalid_axis):
        _ = Spline(y, 1, 1e100)
    var s = Spline(y)
    for v in [inf[.float64](), nan[.float64]()]:
        with assert_raises(error=Failure.nonfinite_argument):
            _ = s.value(v)
        with assert_raises(error=Failure.nonfinite_data):
            _ = Spline(y, right_slope=v)
        with assert_raises(error=Failure.nonfinite_data):
            _ = Spline(y, left_slope=v)
        y[1] = v
        with assert_raises(error=Failure.nonfinite_data):
            _ = Spline(y)
        y[1] = 2


def test_tiny_offset_large_sample() raises:
    var y: List[Float64] = [0, 1e300, 2e300]
    var line = Spline(y, 1e300)
    assert_true(abs(line.value(1e-200) / 1e-200 - 1) < 1e-13)
    var z: List[Float64] = [0, 1e300, 4e300]
    var parabola = Spline(z)
    assert_true(abs(parabola.value(1e-180) / 1e-60 - 1) < 1e-13)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
