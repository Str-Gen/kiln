"""Rational bounds, monotone images and outward rounding for sinh."""

from std.math import inf, nextafter, sinh, abs
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import RealInterval, interval_sinh, BigInt

comptime I = RealInterval


def test_series() raises:
    for k in range(1, 33):
        var den = BigInt(1)
        var p = BigInt()
        var power = BigInt(1)
        for j in range(1, 41):
            power = power * BigInt(k)
            var scale = BigInt(32 * j)
            p = p * scale
            den = den * scale
            if j % 2 == 1:
                p = p + power
        var a = interval_sinh(I(Float64(k) / 32))
        var q = Float64(1 << 60)
        assert_true(BigInt(Int(a.lower() * q)) * den <= p << 60)
        assert_true(BigInt(Int(a.upper() * q)) * den >= (p + power) << 60)
        assert_equal(nextafter(a.lower(), Float64(2)), a.upper())


def test_extremes() raises:
    var top = inf[.float64]()
    var tiny = bitcast[.float64](UInt64(1))
    assert_true(interval_sinh(I()).is_empty())
    assert_true(interval_sinh(I(-0.0)) == I(0))
    assert_true(interval_sinh(I.whole()) == I.whole())
    assert_true(interval_sinh(I(-tiny, tiny)) == I(-2 * tiny, 2 * tiny))
    assert_true(interval_sinh(I(0, top)) == I(0, top))
    assert_true(interval_sinh(I(-top, -711)) == I(-top, -Float64.max_finite))
    assert_true(
        interval_sinh(I(711, Float64.max_finite)) == I(Float64.max_finite, top)
    )
    assert_true(interval_sinh(I(710)).upper() < top)
    var cut = Float64(1) / Float64(1 << 28)
    for x in [cut, 0.5, 1.0, 20.0, 709.0, 710.0]:
        var y = nextafter(x, top)
        var a = interval_sinh(I(x, y))
        assert_true(a == -interval_sinh(I(-y, -x)))
        assert_equal(a.lower(), interval_sinh(I(x)).lower())
        assert_equal(a.upper(), interval_sinh(I(y)).upper())


def test_order_and_stdlib() raises:
    var prev = Float64(0)
    for k in range(1, 8193):
        var x = Float64(k) / 16
        var a = interval_sinh(I(x))
        assert_true(a.lower() > prev)
        assert_true(a == -interval_sinh(I(-x)))
        assert_equal(nextafter(a.lower(), inf[.float64]()), a.upper())
        assert_true(abs(sinh(x) - a.lower()) <= a.upper() * 2e-15)
        prev = a.upper()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
