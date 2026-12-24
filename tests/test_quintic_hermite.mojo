"""Knot jets, standalone derivatives and grouped queries on unequal intervals."""
from std.math import inf, nan
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import QuinticHermite, InterpolationError
from hermite_model import samples, check_polynomial


def test_quintic_all_polynomial_degrees() raises:
    var x: List[Float64] = [-1.5, -1.0, -0.75, -0.125, 0.0, 0.75, 1.75]
    for degree in range(6):
        var z0 = samples(x, degree, 0)
        var z1 = samples(x, degree, 1)
        var z2 = samples(x, degree, 2)
        var c = QuinticHermite(x, z0, z1, z2)
        for i in range(-48, 57):
            var q = Float64(i) / 32
            check_polynomial(q, c.value(q), degree, 0)
            comptime for k in range(1, 3):
                check_polynomial(q, c.derivative[k](q), degree, k)


def test_quintic_grouped_tails_and_order() raises:
    var x: List[Float64] = [-1.0, -0.5, -0.25, 0.125, 0.75, 1.0]
    var z0 = samples(x, 5, 0)
    var z1 = samples(x, 5, 1)
    var z2 = samples(x, 5, 2)
    var curve = QuinticHermite(x, z0, z1, z2)
    var ordered: List[Float64] = [3.0]
    var mixed: List[Float64] = [1.0, 2.0, 3.0]
    for i in range(147):
        ordered.append(Float64(i // 2 - 36) / 40)
        mixed.append(Float64((i * 37) % 81 - 40) / 40)
    for n in [0, 1, 2, 3, 7, 8, 9, 16, 19, 65, 147]:
        var a = Span(ordered)[1 : 1 + n]
        var b = Span(mixed)[3 : 3 + n]
        comptime for width in [1, 2, 4, 8]:
            var av = curve.values_sorted[width](a)
            var bv = curve.values[width](b)
            assert_equal(len(av), n)
            assert_equal(len(bv), n)
            for i in range(n):
                check_polynomial(a[i], av[i], 5, 0)
                check_polynomial(b[i], bv[i], 5, 0)
            var ad = curve.derivatives_sorted[2, width](a)
            var bd = curve.derivatives[2, width](b)
            for i in range(n):
                check_polynomial(a[i], ad[i], 5, 2)
                check_polynomial(b[i], bd[i], 5, 2)


def test_quintic_knots_and_copies() raises:
    var x: List[Float64] = [0.0, 0.25, 2.0, 3.0, 3.5]
    var z: List[Float64] = [-1.0, 2.0, -0.0, 4.0, 0.5]
    var a = QuinticHermite(x, z, z, z)
    var c = a.copy()
    var want = z.copy()
    z.clear()
    assert_equal(len(c), len(x))
    var values = c.values[4](x)
    var slopes = c.derivatives[2, 4](x)
    for i in range(len(x)):
        var expected = bitcast[.uint64](want[i])
        assert_equal(bitcast[.uint64](values[i]), expected)
        assert_equal(bitcast[.uint64](slopes[i]), expected)
        assert_equal(bitcast[.uint64](c.value(x[i])), expected)
        comptime for k in range(1, 3):
            assert_equal(bitcast[.uint64](c.derivative[k](x[i])), expected)


def test_quintic_errors_and_empty_inputs() raises:
    var x: List[Float64] = [1.0, 2.0, 3.0]
    var y: List[Float64] = [0.0, 1.0, -2.0]
    var z = List[Float64](length=3, fill=0)
    var c = QuinticHermite(x, y, z, z)
    var q = List[Float64]()
    assert_equal(len(c.values(q)), 0)
    assert_equal(len(c.derivatives_sorted(q)), 0)
    with assert_raises(error=InterpolationError.invalid_shape):
        _ = QuinticHermite(x, y, z, q)
    with assert_raises(error=InterpolationError.nonfinite_argument):
        _ = c.value(inf[.float64]())
    with assert_raises(error=InterpolationError.out_of_domain):
        _ = c.derivative(3.125)
    q = [1.0, 2.0, 1.5, 4.0, 2.5]
    with assert_raises(error=InterpolationError.decreasing_query):
        _ = c.values_sorted[4](q)
    with assert_raises(error=InterpolationError.out_of_domain):
        _ = c.values[4](q)
    z[1] = nan[.float64]()
    with assert_raises(error=InterpolationError.nonfinite_data):
        _ = QuinticHermite(x, y, y, z)
    x[1] = x[0]
    with assert_raises(error=InterpolationError.invalid_axis):
        _ = QuinticHermite(x, y, y, y)


def test_quintic_constant_and_linear_extreme_spacings() raises:
    for extent in [Float64(1e-200), Float64(1e200)]:
        var x: List[Float64] = [0.0, extent]
        var constant: List[Float64] = [1.4e308, 1.4e308]
        var z = List[Float64](length=2, fill=0)
        var one = List[Float64](length=2, fill=1)
        var c = QuinticHermite(x, constant, z, z)
        assert_equal(c.value(extent / 2), 1.4e308)
        assert_equal(c.derivative[2](extent / 2), 0.0)
        var line = QuinticHermite(x, x, one, z)
        assert_true(abs(line.value(extent / 2) / extent - 0.5) < 1e-13)
        assert_true(abs(line.derivative(extent / 2) - 1.0) < 1e-12)


def test_quintic_unrepresentable_derivative() raises:
    var x: List[Float64] = [0.0, 1e-300]
    var y: List[Float64] = [0.0, 1e300]
    var z: List[Float64] = [0.0, 0.0]
    var c = QuinticHermite(x, y, z, z)
    assert_equal(c.derivative(0.0), 0.0)
    with assert_raises(error=InterpolationError.arithmetic_failure):
        _ = c.derivative(5e-301)
    var q: List[Float64] = [0.0, 0.0, 1e-300, 5e-301]
    with assert_raises(error=InterpolationError.arithmetic_failure):
        _ = c.derivatives[1, 4](q)


def test_quintic_tiny_endpoint_weights() raises:
    var x: List[Float64] = [0.0, 1.0]
    var y: List[Float64] = [0.0, 1e300]
    var z: List[Float64] = [0.0, 0.0]
    var curve = QuinticHermite(x, y, z, z)
    # For q near zero the leading term is 10 q^3 * 1e300.
    var q = Float64(1e-110)
    var expected = Float64(1e-29)
    assert_true(abs(curve.value(q) / expected - 1) < 1e-13)
    var mixed: List[Float64] = [0.0, 1.0, q, 0.25, 0.0, q, 0.5, 1.0, q]
    comptime for w in [1, 2, 4, 8]:
        var v = curve.values[w](mixed)
        for i in [2, 5, 8]:
            assert_true(abs(v[i] / expected - 1) < 1e-13)
        assert_equal(v[1], y[1])
    x[1] = 1e-30
    var narrow = QuinticHermite(x, y, z, z)
    assert_equal(narrow.derivative[2](0.5 * x[1]), 0.0)
    var slope = narrow.derivative(1e-290)
    assert_true(abs(slope / 3e-189 - 1) < 1e-13)


def test_quintic_tiny_polynomial_data() raises:
    var x: List[Float64] = [-1.125, -0.75, -0.125, 0.0, 0.375, 0.75, 1.0]
    comptime degree = 5
    var scale = Float64(1e-230)
    var z0 = samples(x, degree, 0)
    for i in range(len(x)):
        z0[i] *= scale
    var z1 = samples(x, degree, 1)
    for i in range(len(x)):
        z1[i] *= scale
    var z2 = samples(x, degree, 2)
    for i in range(len(x)):
        z2[i] *= scale
    var curve = QuinticHermite(x, z0, z1, z2)
    var q = List[Float64]()
    for i in range(-35, 32):
        q.append(Float64(i) / 32)
    var v = curve.values[4](q)
    for i in range(len(q)):
        check_polynomial(q[i], v[i] / scale, degree, 0)
    comptime for d in range(1, 3):
        var deriv = curve.derivatives_sorted[d, 4](q)
        for i in range(len(q)):
            check_polynomial(q[i], deriv[i] / scale, degree, d)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
