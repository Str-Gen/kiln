"""Exact alternating sums, reciprocal reduction and asymptotic limits."""

from std.math import abs, atan, inf, nextafter
from std.memory import bitcast
from std.testing import TestSuite, assert_true, assert_equal
from datastructures import BigInt, RealInterval, interval_atan

comptime I = RealInterval


def test_series() raises:
    for k in range(1, 17):
        # 2^160 times x, followed by multiplication by x^2 <= 1/4.
        # The accumulated power error stays below 4/3 units.
        var power = BigInt(k) << 155
        var p = BigInt()
        for i in range(80):
            var term = power // BigInt(2 * i + 1)
            p = p - term if i % 2 else p + term
            power = (power * BigInt(k * k)) >> 10
        # Each term loses < 7/3 units, the alternating remainder < 1.
        var a = interval_atan(I(Float64(k) / 32))
        var q = Float64(1 << 60)
        assert_true((BigInt(Int(a.lower() * q)) << 100) <= p - BigInt(200))
        assert_true((BigInt(Int(a.upper() * q)) << 100) >= p + BigInt(200))


def test_reciprocal() raises:
    var half = bitcast[.float64](UInt64(0x3FF921FB54442D18))
    var upper = nextafter(half, Float64(2))
    for j in range(1024):
        var x = bitcast[.float64](UInt64(j + 1023) << 52)
        var a = interval_atan(I(x))
        var b = interval_atan(I(1 / x))
        var total = a + b
        assert_true(total.contains(half))
        assert_true(total.contains(upper))
        assert_true(a == -interval_atan(I(-x)))
    assert_true(interval_atan(I(Float64.max_finite)) == I(half, upper))
    assert_true(interval_atan(I.whole()) == I(-upper, upper))
    assert_true(interval_atan(I(0, inf[.float64]())) == I(0, upper))


def test_grid_and_stdlib() raises:
    var tiny = bitcast[.float64](UInt64(1))
    assert_true(interval_atan(I()).is_empty())
    assert_true(interval_atan(I(0)) == I(0))
    assert_true(interval_atan(I(tiny)) == I(0, tiny))
    assert_true(interval_atan(I(-tiny, tiny)) == I(-tiny, tiny))
    var prev = Float64(0)
    for k in range(1, 8193):
        var x = Float64(k) / 1024
        var a = interval_atan(I(x))
        assert_true(a.lower() > prev)
        assert_equal(nextafter(a.lower(), Float64(2)), a.upper())
        assert_true(abs(atan(x) - a.lower()) <= a.upper() * 2e-15)
        assert_true(interval_atan(I(-x, x)) == I(-a.upper(), a.upper()))
        prev = a.upper()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
