"""Checked chain rules against the standard library and Taylor jets."""

from std.math import exp, sin, cos, log, sqrt, iota, inf
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import (
    MixedJet,
    TaylorJet,
    UnarySecondDerivative,
    DifferentiationError,
)


struct _Quartic(UnarySecondDerivative):
    @staticmethod
    def evaluate[
        w: Int
    ](x: SIMD[.float64, w]) raises DifferentiationError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w], SIMD[.float64, w]
    ]:
        return x * x * x * x, 4 * x * x * x, 12 * x * x


struct _Restricted(UnarySecondDerivative):
    @staticmethod
    def evaluate[
        w: Int
    ](x: SIMD[.float64, w]) raises DifferentiationError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w], SIMD[.float64, w]
    ]:
        if x.lt(0).reduce_or():
            raise DifferentiationError.domain_error()
        return x, x, SIMD[.float64, w](inf[DType.float64]())


def _close(x: Float64, y: Float64) raises:
    assert_true(abs(x - y) <= 2e-12 * (1 + abs(y)))


def _check[
    w: Int
](
    z: MixedJet[2, w],
    lane: Int,
    v: Float64,
    first: Float64,
    second: Float64,
    a: Float64,
    b: Float64,
) raises:
    # Underlying expression x*y + 2.
    _close(z.value()[lane], v)
    _close(z.first(0)[lane], first * b)
    _close(z.first(1)[lane], first * a)
    _close(z.second(0, 0)[lane], second * b * b)
    _close(z.second(0, 1)[lane], second * a * b + first)
    _close(z.second(1, 1)[lane], second * a * a)


def _all[w: Int]() raises:
    comptime J = MixedJet[2, w]
    for q in range(0, 128, w):
        var a = iota[.float64, w](Float64(q - 64)) / 64
        var b = a / 2 + 1
        var x = J.variable(a, 0)
        var y = J.variable(b, 1)
        var z = x * y + J(J.Vector(2))
        var s, c = z.sincos()
        var sine = z.sin()
        var cosine = z.cos()
        var root = z.sqrt()
        var logarithm = z.log()
        var exponential = z.exp()
        var power = z.compose[_Quartic]()
        for k in range(w):
            var p = a[k]
            var r = b[k]
            var v = p * r + 2
            _check(s, k, sin(v), cos(v), -sin(v), p, r)
            _check(c, k, cos(v), -sin(v), -cos(v), p, r)
            _check(sine, k, sin(v), cos(v), -sin(v), p, r)
            _check(cosine, k, cos(v), -sin(v), -cos(v), p, r)
            _check(root, k, sqrt(v), 0.5 / sqrt(v), -0.25 / (v * sqrt(v)), p, r)
            _check(logarithm, k, log(v), 1 / v, -1 / (v * v), p, r)
            _check(exponential, k, exp(v), exp(v), exp(v), p, r)
            _check(power, k, v * v * v * v, 4 * v * v * v, 12 * v * v, p, r)


def test_all_rules_and_widths() raises:
    comptime for w in [1, 2, 4, 8]:
        _all[w]()


def test_taylor_restrictions_on_nested_chain() raises:
    var x = MixedJet[2].variable(0.75, 0)
    var y = MixedJet[2].variable(1.75, 1)
    var f = (x.sin() * y.exp()).sqrt().log()
    for i in range(-4, 5):
        for j in range(-4, 5):
            var a = Float64(i)
            var b = Float64(j)
            var u = TaylorJet[2].seeded(0.75, a)
            var v = TaylorJet[2].seeded(1.75, b)
            var s, _ = u.sincos()
            var t = (s * v.exp()).sqrt().log()
            _close(f.value(), t.value())
            _close(f.first(0) * a + f.first(1) * b, t.derivative(1))
            _close(
                f.second(0, 0) * a * a
                + 2 * f.second(1, 0) * a * b
                + f.second(1, 1) * b * b,
                t.derivative(2),
            )


def test_tiny_scaled_direction() raises:
    comptime J = MixedJet[1]
    var g: J.Gradient = [1e-310]
    var h: J.Curvature = [0]
    var z = J.seeded(1e-310, g, h)
    var l = z.log()
    assert_equal(l.first(0), 1.0)
    assert_equal(l.second(0, 0), -1.0)
    var r = z.sqrt()
    _close(r.first(0) / r.value(), 0.5)
    _close(r.second(0, 0) / r.value(), -0.25)
    var c = J(1e-310)
    assert_equal(c.log().second(0, 0), 0.0)
    assert_equal(c.sqrt().second(0, 0), 0.0)


def test_bad_primitives_and_lanes() raises:
    comptime E = DifferentiationError
    comptime J = MixedJet[2, 4]
    for value in [-1.0, 0.0, -0.0]:
        var x = J.variable(J.Vector(1, 2, value, 3), 0)
        with assert_raises(error=E.domain_error()):
            _ = x.sqrt()
        with assert_raises(error=E.domain_error()):
            _ = x.log()
    with assert_raises(error=E.nonfinite_result()):
        _ = J(J.Vector(0, 710, 0, 1)).exp()
    with assert_raises(error=E.domain_error()):
        _ = J(J.Vector(-1)).compose[_Restricted]()
    with assert_raises(error=E.nonfinite_result()):
        _ = J(J.Vector(0)).compose[_Restricted]()
    with assert_raises(error=E.nonfinite_result()):
        _ = MixedJet[1].variable(1e-250, 0).log()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
