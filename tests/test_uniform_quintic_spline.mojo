"""C4 spline checks against global and piecewise quintics."""

from std.math import inf, nan, nextafter
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    InterpolationError as Failure,
    UniformQuinticSpline as Spline,
)


def near(a: Float64, b: Float64) raises:
    assert_true(abs(a - b) <= 2e-10 * max(Float64(1), abs(b)))


def _model(t: Float64, piecewise: Bool) -> Tuple[Float64, Float64, Float64]:
    var a = 1 + t * (2 + t * (0.125 + t * (-1.5 + t * t)))
    var b = 2 + t * (0.25 + t * (-4.5 + 5 * t * t))
    var c = 0.25 + t * (-9 + 20 * t * t)
    if piecewise:
        for i in range(-6, 6):
            var u = max(t - Float64(i) / 4, Float64(0))
            var w = Float64((i + 7) * 11 % 7 - 3) / 16
            var cube = w * u * u * u
            a += cube * u * u
            b += 5 * cube * u
            c += 20 * cube
    return a, b, c


def test_global_polynomial_all_endpoint_masks() raises:
    for n in [2, 3, 7, 8, 19]:
        var y = List[Float64]()
        for i in range(n):
            y.append(_model(Float64(i) / 8 - 1, False)[0])
        var left = _model(-1, False)
        var right = _model(Float64(n - 1) / 8 - 1, False)
        for mask in range(16):
            var a: Optional[Float64] = None
            var b: Optional[Float64] = None
            var c: Optional[Float64] = None
            var d: Optional[Float64] = None
            if mask & 1:
                a = left[1]
            if mask & 2:
                b = right[1]
            if mask & 4:
                c = left[2]
            if mask & 8:
                d = right[2]
            if (n < 7 and (mask & 3) != 3) or (n < 8 and (mask & 12) != 12):
                with assert_raises(error=Failure.invalid_shape):
                    _ = Spline(y, 0.125, -1, a, b, c, d)
                continue
            var s = Spline(y, 0.125, -1, a, b, c, d)
            for i in range(16 * (n - 1) + 1):
                var x = Float64(i) / 128 - 1
                var v, p, q = _model(x, False)
                near(s.value(x), v)
                near(s.derivative(x), p)
                near(s.derivative[2](x), q)
                if i % 16 == 0:
                    assert_equal(s.value(x), y[i // 16])


def test_truncated_fifth_powers() raises:
    var y = List[Float64]()
    for i in range(17):
        y.append(_model(Float64(i) / 4 - 2, True)[0])
    var l = _model(-2, True)
    var r = _model(2, True)
    var s = Spline(y, 0.25, -2, l[1], r[1], l[2], r[2])
    for i in range(1025):
        var x = Float64(i) / 256 - 2
        var v, p, q = _model(x, True)
        near(s.value(x), v)
        near(s.derivative(x), p)
        near(s.derivative[2](x), q)


def test_reflection_and_ownership() raises:
    var y = List[Float64]()
    var z = List[Float64]()
    for i in range(257):
        y.append(Float64((i * i + 17 * i) % 83 - 41) / 16)
    for i in range(257):
        z.append(y[256 - i])
    var s = Spline(y)
    var rev = Spline(z)
    var twin = s.copy()
    y[0] = 99
    assert_equal(twin.value(0), z[256])
    for i in range(4097):
        var x = Float64(i) / 16
        near(s.value(x), rev.value(256 - x))
        near(s.derivative(x), -rev.derivative(256 - x))
        near(twin.derivative[2](x), rev.derivative[2](256 - x))


def test_endpoint_constraints_and_scale() raises:
    var big = Float64.max_finite
    var y = List[Float64](length=8, fill=big)
    var flat = Spline(y)
    assert_equal(flat.value(0.625), big)
    assert_equal(flat.derivative(2), 0)
    assert_equal(flat.derivative[2](4.5), 0)
    var tiny = bitcast[.float64](UInt64(1))
    var z: List[Float64] = [0, tiny]
    var line = Spline(
        z, tiny, 0, Float64(1), Float64(1), Float64(0), Float64(0)
    )
    assert_equal(line.value(tiny), tiny)
    assert_equal(line.derivative(tiny), 1)
    var steep = Spline(List[Float64](length=8, fill=0), 8, 0, left_second=big)
    assert_equal(steep.derivative[2](0), big)
    var wide: List[Float64] = [-big, big]
    var zero = Float64(0)
    var s = Spline(wide, 0.25, 0, zero, zero, zero, zero)
    with assert_raises(error=Failure.arithmetic_failure):
        _ = s.derivative(0.125)
    with assert_raises(error=Failure.arithmetic_failure):
        _ = s.derivative[2](0.0625)


def test_domains_and_empty() raises:
    var y = List[Float64](length=8, fill=1)
    for i in range(8):
        with assert_raises(error=Failure.invalid_shape):
            _ = Spline(y[:i])
    with assert_raises(error=Failure.invalid_axis):
        _ = Spline(y, 0)
    with assert_raises(error=Failure.invalid_axis):
        _ = Spline(y, 1, 1e100)
    var s = Spline(y)
    for x in [nextafter(Float64(0), -1), nextafter(Float64(7), 8)]:
        with assert_raises(error=Failure.out_of_domain):
            _ = s.derivative[2](x)
    for x in [inf[.float64](), nan[.float64]()]:
        with assert_raises(error=Failure.nonfinite_argument):
            _ = s.value(x)
        with assert_raises(error=Failure.nonfinite_data):
            _ = Spline(y, left_second=x)
        with assert_raises(error=Failure.nonfinite_data):
            _ = Spline(y, right_slope=x)
        y[1] = x
        with assert_raises(error=Failure.nonfinite_data):
            _ = Spline(y)
        y[1] = 1


def test_tiny_offset_large_sample() raises:
    var y: List[Float64] = [0, 1e300]
    var zero = Float64(0)
    var one = Float64(1)
    var line = Spline(y, 1e300, 0, one, one, zero, zero)
    assert_true(abs(line.value(1e-200) / 1e-200 - 1) < 1e-13)
    var s = Spline(y, 1, 0, zero, zero, zero, zero)
    assert_true(abs(s.value(1e-110) / 1e-29 - 1) < 1e-13)
    assert_true(abs(s.derivative(1e-200) / 3e-99 - 1) < 1e-13)
    var small = Spline(y, 1e-30, 0, zero, zero, zero, zero)
    assert_true(abs(small.derivative(1e-290) / 3e-189 - 1) < 1e-13)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
