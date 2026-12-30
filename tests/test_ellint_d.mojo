"""Legendre D tests independent of the first/second-kind subtraction."""

from std.collections import ImmSpan
from std.math import asinh, asin, cos, inf, ldexp, nan, nextafter, pi, sin, tan
from std.memory import bitcast
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    SpecialFunctionError as Failure,
    ellint_1,
    ellint_2,
    ellint_d,
    ellint_d_many,
)
from elliptic_model import integrate, near


def test_angle_model_and_difference() raises:
    for i in range(16):
        var k = Float64(i) / 16
        near(ellint_d(k), integrate(4, k, 0, pi / 2))
        near(ellint_d(k, pi / 2), ellint_d(k))
        for phi in [Float64(0.125), -0.7, 1.25, 4.125, 7.625]:
            var d = ellint_d(k, phi)
            near(d, integrate(4, k, 0, phi))
            assert_equal(ellint_d(-k, -phi), -d)
            if k >= 0.375 and abs(phi) >= 0.5:
                near(d, (ellint_1(k, phi) - ellint_2(k, phi)) / (k * k))
            near(ellint_d(k, phi + 2 * pi), 4 * ellint_d(k) + d)


def test_zero_modulus_and_small_arcs() raises:
    assert_equal(ellint_d(0), Float64(pi / 4))
    for phi in [Float64(0.25), 0.75, pi / 2, 2.1, 3.8, -19.5]:
        near(ellint_d(0, phi), (phi - sin(phi) * cos(phi)) / 2)
    for k in [Float64(0), 1e-300, 1e-10, 0.75, 1, 1.5]:
        for phi in [Float64(1e-8), 1e-32, 1e-100, 1e-105, 1e-107, 1e-108]:
            near(ellint_d(k, phi), phi * phi * phi / 3)
        assert_equal(bitcast[.uint64](ellint_d(k, -0.0)), UInt64(1) << 63)
        assert_equal(bitcast[.uint64](ellint_d(k, -1e-120)), UInt64(1) << 63)
    near(ellint_d(1e-200, 1.2), ellint_d(0, 1.2))
    var s = ldexp(Float64(1), -358)
    assert_equal(ellint_d(0, s), Float64(0))
    assert_equal(bitcast[.uint64](ellint_d(0, 2 * s)), UInt64(3))


def test_turning_points_and_poles() raises:
    var edge = Float64(pi / 2)
    for phi in [Float64(0.25), 1.0, 1.5, nextafter(edge, 0)]:
        near(ellint_d(1, phi), asinh(tan(phi)) - sin(phi))
    var k = nextafter(Float64(1), 0)
    near(ellint_d(k), (ellint_1(k) - ellint_2(k)) / (k * k))
    near(ellint_d(k, -edge), -ellint_d(k))
    for k2 in [Float64(1.25), 2, 8, 1024]:
        var turn = asin(1 / k2)
        var phi = turn * 0.75
        near(ellint_d(k2, phi), integrate(4, k2, 0, phi))
        var below = nextafter(turn, 0)
        var above = nextafter(turn, 2)
        assert_true(ellint_d(k2, below) > ellint_d(k2, phi))
        with assert_raises(error=Failure.domain(0)):
            _ = ellint_d(k2, above)
    with assert_raises(error=Failure.pole(0)):
        _ = ellint_d(-1)
    with assert_raises(error=Failure.pole(0)):
        _ = ellint_d(1, edge)
    with assert_raises(error=Failure.pole(0)):
        _ = ellint_d(-1, -10)
    with assert_raises(error=Failure.domain(0)):
        _ = ellint_d(-1.5)
    with assert_raises(error=Failure.domain(0)):
        _ = ellint_d(2, pi)


def test_huge_advance_and_overflow() raises:
    var big = Float64.max_finite
    assert_equal(ellint_d(0, big), big / 2)
    near(ellint_d(0.5, -1e280), -1e280 * (ellint_d(0.5) / (pi / 2)))
    near(ellint_d(0.75, 1e16), 1e16 * (ellint_d(0.75) / (pi / 2)))
    with assert_raises(error=Failure.overflow(0)):
        _ = ellint_d(0.99, big)
    assert_equal(ellint_d(big, 1e-310), Float64(0))
    with assert_raises(error=Failure.domain(0)):
        _ = ellint_d(big, 1e-305)


def test_all_widths_and_tails() raises:
    var k: List[Float64] = [
        0,
        0,
        0.5,
        -0.9,
        0.98,
        1e-210,
        1e-6,
        0.62,
        0.77,
        -0.95,
        0.99999,
        0.5,
        0.5,
        0.125,
        0.5,
        0.99,
        0.8,
        0.1,
    ]
    var p: List[Float64] = [
        0,
        0.1,
        -0.5,
        -0.1,
        pi / 2,
        1.5,
        1.6,
        1e30,
        -pi,
        2.4,
        1e-30,
        -0.0,
        1e-105,
        1e-108,
        -3.1,
        -1.7,
        -7,
        4.7,
    ]
    comptime for w in [1, 2, 4, 8, simd_width_of[Float64]()]:
        for n in range(len(k)):
            var x = ImmSpan(k)[1 : n + 1]
            var y = ImmSpan(p)[1 : n + 1]
            var h = ellint_d_many[w](x)
            var a = ellint_d_many[w](x, y)
            assert_equal(len(h), n)
            assert_equal(len(a), n)
            for i in range(n):
                near(h[i], ellint_d(x[i]))
                near(a[i], ellint_d(x[i], y[i]))
    k[4] = 1
    k[6] = 2
    p[4] = -0.5
    p[6] = 0.25
    var b = ellint_d_many[4](k, p)
    near(b[4], integrate(4, 1, 0, -0.5))
    near(b[6], integrate(4, 2, 0, 0.25))


def test_failure_order_and_shapes() raises:
    var k: List[Float64] = [0, 0.5, 1, 2, nan[.float64]()]
    var p: List[Float64] = [0, 1, 0.125, 0.75, inf[.float64]()]
    with assert_raises(error=Failure.nonfinite_argument(0)):
        _ = ellint_d(2, inf[.float64]())
    with assert_raises(error=Failure.nonfinite_argument(0)):
        _ = ellint_d(nan[.float64]())
    comptime for w in [1, 2, 4, 8]:
        with assert_raises(error=Failure.pole(2)):
            _ = ellint_d_many[w](k)
        with assert_raises(error=Failure.domain(3)):
            _ = ellint_d_many[w](k, p)
        with assert_raises(error=Failure.length_mismatch()):
            _ = ellint_d_many[w](k, ImmSpan(p)[1:])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
