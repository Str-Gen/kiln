"""Heuman lambda by independent complementary integrals and endpoint laws."""

from std.math import nextafter, pi, sin, sqrt
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import (
    heuman_lambda,
    ellint_2,
)
from elliptic_model import integrate, near
from amplitude_model import check_widths, check_failures


def test_complementary_identity() raises:
    for i in range(3, 16):
        var k = Float64(i) / 16
        var other = sqrt((1 - k) * (1 + k))
        var first = integrate(1, k, 0, pi / 2)
        var second = integrate(2, k, 0, pi / 2)
        for phi in [Float64(0.125), 0.4, 1.25, 1.5, 2.1, 3.8, 7.625]:
            var f = integrate(1, other, 0, phi)
            var e = integrate(2, other, 0, phi)
            var model = (second * f + first * (e - f)) / (pi / 2)
            var r = heuman_lambda(k, phi)
            near(r, model)
            assert_equal(heuman_lambda(-k, -phi), -r)
            near(heuman_lambda(k, phi + pi), 2 + r)
            near(heuman_lambda(k, pi - phi), 2 - r)


def test_quarters_and_endpoints() raises:
    var q = Float64(pi / 2)
    for k in [Float64(0), 1e-250, 0.25, 0.5, 0.95, nextafter(Float64(1), 0), 1]:
        assert_equal(heuman_lambda(k, q), Float64(1))
        assert_equal(heuman_lambda(k, -q), Float64(-1))
        assert_equal(heuman_lambda(k, pi), Float64(2))
        assert_equal(bitcast[.uint64](heuman_lambda(k, -0.0)), UInt64(1) << 63)
        near(heuman_lambda(k, nextafter(q, 0)), 1)
        near(heuman_lambda(k, nextafter(q, 2)), 1)
        var previous = Float64(-1)
        for i in range(257):
            var r = heuman_lambda(k, Float64(i) * q / 256)
            assert_true(previous <= r and r <= 1)
            previous = r
    for p in [Float64(0.01), 0.75, 1, 1.125, q]:
        near(heuman_lambda(0, p), sin(p))
        near(heuman_lambda(0, p + pi), 2 + sin(p))
        near(heuman_lambda(0, pi - p), 2 - sin(p))
        near(heuman_lambda(1, p), p / q)
        near(heuman_lambda(1e-150, p), sin(p))


def test_tiny_and_large_amplitudes() raises:
    var q = Float64(pi / 2)
    var tiny = bitcast[.float64](UInt64(1))
    for k in [Float64(0), 1e-160, 0.5, 0.9, nextafter(Float64(1), 0), 1]:
        var slope = ellint_2(k) / q
        for p in [Float64(1e-8), 1e-50, 1e-170, 1e-310, tiny]:
            near(heuman_lambda(k, p), p * slope)
            near(heuman_lambda(k, -p), -p * slope)
        assert_equal(heuman_lambda(k, tiny), tiny)
        for p in [
            Float64(1 << 45),
            Float64(1 << 46),
            1e20,
            -1e110,
            1e300,
            Float64.max_finite,
        ]:
            near(heuman_lambda(k, p), p / q)


def test_thin_complement_and_near_quarter() raises:
    var q = Float64(pi / 2)
    for k in [
        Float64(1e-300),
        1e-150,
        1e-20,
        1e-10,
        0.5,
        0.99999,
        nextafter(Float64(1), 0),
    ]:
        for i in range(1, 55):
            var h = Float64(1) / Float64(1 << i)
            var a = heuman_lambda(k, q - h)
            var b = heuman_lambda(k, q + h)
            assert_true(a >= 0 and a <= 1 and b >= 1 and b <= 2)
            near(a + b, 2)
            near(heuman_lambda(k, 3 * q - h), 2 + a)
            if k < 1e-12:
                near(a, sin(q - h))


def test_widths_on_offsets_and_tails() raises:
    check_widths[True]()


def test_invalid_and_error_precedence() raises:
    check_failures[True]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
