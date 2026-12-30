"""Analytic products, direct quotient recurrences and direction checks."""

from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from std.math import iota
from datastructures import MixedJet, TaylorJet, DifferentiationError


def _close(x: Float64, y: Float64) raises:
    assert_true(abs(x - y) <= 2e-13 * (1 + abs(y)))


def _poly[w: Int]() raises:
    comptime J = MixedJet[3, w]
    for q in range(0, 128, w):
        var a = iota[.float64, w](Float64(q - 64)) / 16
        var b = J.Vector(2) - a / 4
        var c = a * 3 + 1
        var x = J.variable(a, 0)
        var y = J.variable(b, 1)
        var z = J.variable(c, 2)
        var f = x * x * y + y * y * z + x * z * z
        for k in range(w):
            var p = a[k]
            var r = b[k]
            var s = c[k]
            assert_equal(f.value()[k], p * p * r + r * r * s + p * s * s)
            assert_equal(f.first(0)[k], 2 * p * r + s * s)
            assert_equal(f.first(1)[k], p * p + 2 * r * s)
            assert_equal(f.first(2)[k], r * r + 2 * p * s)
            assert_equal(f.second(0, 0)[k], 2 * r)
            assert_equal(f.second(0, 1)[k], 2 * p)
            assert_equal(f.second(0, 2)[k], 2 * s)
            assert_equal(f.second(1, 1)[k], 2 * s)
            assert_equal(f.second(2, 1)[k], 2 * r)
            assert_equal(f.second(2, 2)[k], 2 * p)
        var ratio = x * x / y
        for k in range(w):
            var p = a[k]
            var r = b[k]
            _close(ratio.value()[k], p * p / r)
            _close(ratio.first(0)[k], 2 * p / r)
            _close(ratio.first(1)[k], -p * p / (r * r))
            _close(ratio.second(0, 0)[k], 2 / r)
            _close(ratio.second(1, 0)[k], -2 * p / (r * r))
            _close(ratio.second(1, 1)[k], 2 * p * p / (r * r * r))
            assert_equal(ratio.second(0, 2)[k], 0.0)


def test_polynomial_and_quotient_all_widths() raises:
    comptime for width in [1, 2, 4, 8]:
        _poly[width]()


def test_arbitrary_curvature_round_trip() raises:
    comptime J = MixedJet[2]
    var g: J.Gradient = [7, -5]
    var h: J.Curvature = [2, 11, -4]
    var x = J.seeded(-1, g, h)
    var g2: J.Gradient = [3, 0]
    var y = J.seeded(4, g2, h)
    var z = (x * y) / y
    assert_equal(z.value(), x.value())
    for i in range(2):
        assert_equal(z.first(i), x.first(i))
        for j in range(2):
            assert_equal(z.second(i, j), x.second(i, j))


def test_nonlinear_denominator_against_taylor_restrictions() raises:
    comptime J = MixedJet[2]
    var x = J.variable(1.75, 0)
    var y = J.variable(-2.25, 1)
    var f = (x * y + x) / (x * x + y * y)
    for i in range(-4, 5):
        for j in range(-4, 5):
            var u = Float64(i)
            var v = Float64(j)
            var a = TaylorJet[2].seeded(x.value(), u)
            var b = TaylorJet[2].seeded(y.value(), v)
            var target = (a * b + a) / (a * a + b * b)
            _close(f.value(), target.value())
            _close(u * f.first(0) + v * f.first(1), target.derivative(1))
            _close(
                u * u * f.second(0, 0)
                + 2 * u * v * f.second(0, 1)
                + v * v * f.second(1, 1),
                target.derivative(2),
            )


def test_division_without_reciprocal_and_failures() raises:
    comptime J = MixedJet[2]
    comptime E = DifferentiationError
    var x = J.variable(1e-310, 0)
    var one = x / x
    assert_equal(one.value(), 1.0)
    assert_equal(one.first(0), 0.0)
    assert_equal(one.second(0, 0), 0.0)
    for z in [0.0, -0.0]:
        with assert_raises(error=E.domain_error()):
            _ = x / J(z)
    with assert_raises(error=E.nonfinite_result()):
        _ = J(1) / x
    with assert_raises(error=E.nonfinite_result()):
        _ = J(1e300) * J(1e300)
    var g: J.Gradient = [1e154, 1]
    var a = J.seeded(0, g, J.Curvature(fill=0))
    with assert_raises(error=E.nonfinite_result()):
        _ = a * a
    comptime V = MixedJet[2, 4]
    var v = V.Vector(1, 2, -0.0, 3)
    with assert_raises(error=E.domain_error()):
        _ = V(V.Vector(0)) / V(v)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
