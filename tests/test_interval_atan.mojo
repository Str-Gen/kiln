"""Exact alternating sums, reciprocal reduction and asymptotic limits."""

from std.math import abs, atan, inf, nextafter
from std.memory import bitcast
from std.testing import TestSuite, assert_true, assert_equal
from datastructures import BigInt, RealInterval, interval_atan

from datastructures.interval_elementary import _TAN_EIGHTH

comptime I = RealInterval


def test_reduction_pivot() raises:
    var pivot = (BigInt(Int(_TAN_EIGHTH >> 64)) << 64) + BigInt.from_unsigned(
        UInt64(_TAN_EIGHTH)
    )
    var root = pivot + (BigInt(1) << 112)
    var goal = BigInt(2) << 224
    assert_true(root * root <= goal)
    var higher = root + BigInt(1)
    assert_true(higher * higher > goal)
    for t in [Float64(0.2), 0.41421356237309503, Float64(2) / 3, 1.0, 1.5, 5.0]:
        var x = nextafter(t, Float64(0))
        var y = nextafter(t, Float64(6))
        var a = interval_atan(I(x, y))
        assert_true(a.lower() <= interval_atan(I(t)).lower())
        assert_true(a.upper() >= interval_atan(I(t)).upper())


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
