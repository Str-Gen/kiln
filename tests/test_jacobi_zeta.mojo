"""Jacobi zeta by independent integrals and limiting arguments."""

from std.collections import ImmSpan
from std.math import abs, cos, inf, ldexp, nan, nextafter, pi, sin
from std.memory import bitcast
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    SpecialFunctionError as Failure,
    jacobi_zeta,
    jacobi_zeta_many,
    ellint_1,
    ellint_d,
)
from elliptic_model import integrate, near


def test_independent_integral_and_period() raises:
    for i in range(1, 16):
        var k = Float64(i) / 16
        var ratio = integrate(2, k, 0, pi / 2) / integrate(1, k, 0, pi / 2)
        for phi in [Float64(0.125), 0.4, 0.875, 1.25, 1.5, 2.1, 3.8, 7.625]:
            var model = integrate(2, k, 0, phi) - ratio * integrate(
                1, k, 0, phi
            )
            var z = jacobi_zeta(k, phi)
            near(z, model, jacobi=True)
            assert_equal(jacobi_zeta(-k, -phi), -z)
            near(jacobi_zeta(k, phi + pi), z)


def test_quarters_and_unit_limit() raises:
    var q = Float64(pi / 2)
    for k in [Float64(0), 0.75, nextafter(Float64(1), 0), 1]:
        assert_equal(jacobi_zeta(k, q), Float64(0))
        assert_equal(jacobi_zeta(k, pi), Float64(0))
        for phi in [-q, Float64(-0.0), Float64(-pi)]:
            assert_equal(bitcast[.uint64](jacobi_zeta(k, phi)), UInt64(1) << 63)
        assert_equal(jacobi_zeta(k, 0), Float64(0))
    assert_equal(jacobi_zeta(1, nextafter(q, 0)), Float64(1))
    assert_equal(jacobi_zeta(-1, nextafter(q, 2)), Float64(-1))
    for phi in [
        Float64(0.125),
        1.25,
        2.0,
        -2.5,
        4.0,
        13.4,
        1e14,
        1e60,
        1e280,
        Float64.max_finite,
    ]:
        near(jacobi_zeta(1, phi), sin(phi) if cos(phi) > 0 else -sin(phi))
        assert_equal(jacobi_zeta(0, phi), Float64(0))
    var k = nextafter(Float64(1), 0)
    assert_true(jacobi_zeta(k, nextafter(q, 0)) > 0)
    assert_true(jacobi_zeta(k, nextafter(q, 2)) < 0)


def test_tiny_modulus_and_angle() raises:
    for k in [Float64(1e-8), 1e-16, 1e-80, 1e-155, 1e-160, 1e-200]:
        for phi in [Float64(-1e-7), 0.1, 0.5, 1.25, 1.625, 4.375, 1e100]:
            near(jacobi_zeta(k, phi), (k * sin(phi)) * (k * cos(phi) / 2))
    for k in [Float64(0.01), 0.75, 0.99, nextafter(Float64(1), 0)]:
        var slope = (k * k) * (ellint_d(k) / ellint_1(k))
        for p in [Float64(1e-10), 1e-75, 1e-180, 1e-300, 1e-312]:
            near(jacobi_zeta(k, p), p * slope)
            near(jacobi_zeta(k, -p), -p * slope)


def test_half_quantum_and_small_modulus_transition() raises:
    # At phi = k the first term is k^3/2. The relative correction
    # starts with (-2/3 + 1/8)*k^2, so the exact value is below half.
    var k = ldexp(Float64(1), -358)
    assert_equal(bitcast[.uint64](jacobi_zeta(k, k)), UInt64(0))
    assert_equal(bitcast[.uint64](jacobi_zeta(k, -k)), UInt64(1) << 63)
    assert_equal(bitcast[.uint64](jacobi_zeta(k, nextafter(k, 1))), UInt64(1))
    var cut = ldexp(Float64(1), -28)
    var phi = Float64(0.75)
    for a in [nextafter(cut, 0), cut, nextafter(cut, 1)]:
        near(jacobi_zeta(a, phi), a * a * sin(phi) * cos(phi) / 2)


def test_widths_on_offsets_and_tails() raises:
    var k: List[Float64] = [
        0,
        0,
        0.8,
        1,
        -1,
        0.125,
        0.75,
        nextafter(Float64(1), 0),
        1e-8,
        1e-155,
        0.9,
        0.5,
        -0.5,
        0.75,
        1e-9,
        1,
        1e-40,
        0.5,
        0.9,
    ]
    var p: List[Float64] = [
        0,
        0.5,
        -5,
        -pi / 2,
        1.6,
        pi,
        -0.0,
        nextafter(Float64(pi / 2), 2),
        1e99,
        0.5,
        1e-308,
        -1.7,
        -0.625,
        1e280,
        2.25,
        Float64.max_finite,
        2.75,
        5.5,
        1e-160,
    ]
    comptime for w in [1, 2, 4, 8, simd_width_of[Float64]()]:
        for n in range(len(k)):
            var x = ImmSpan(k)[1 : n + 1]
            var y = ImmSpan(p)[1 : n + 1]
            var z = jacobi_zeta_many[w](x, y)
            assert_equal(len(z), n)
            for i in range(n):
                near(z[i], jacobi_zeta(x[i], y[i]))
                assert_true(abs(z[i]) <= 1)


def test_invalid_and_error_precedence() raises:
    var k = List[Float64](length=13, fill=0.5)
    var p = k.copy()
    p[12] = nan[.float64]()
    with assert_raises(error=Failure.domain(0)):
        _ = jacobi_zeta(nextafter(Float64(1), 2), 0)
    for bad in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises(error=Failure.nonfinite_argument(0)):
            _ = jacobi_zeta(-2, bad)
        with assert_raises(error=Failure.nonfinite_argument(0)):
            _ = jacobi_zeta(bad, 0)
    comptime for w in [1, 2, 4, 8]:
        with assert_raises(error=Failure.length_mismatch()):
            _ = jacobi_zeta_many[w](ImmSpan(k)[1:], p)
        for i in range(12):
            k[i] = -1.1
            with assert_raises(error=Failure.domain(i)):
                _ = jacobi_zeta_many[w](k, p)
            k[i] = 0
        with assert_raises(error=Failure.nonfinite_argument(12)):
            _ = jacobi_zeta_many[w](k, p)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
