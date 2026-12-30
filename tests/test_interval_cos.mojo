"""Cosine range, exact series brackets, wrapped extrema and large angles."""

from std.math import abs, cos, inf, nextafter, pi
from std.memory import bitcast
from std.testing import TestSuite, assert_true, assert_equal
from datastructures import BigInt, RealInterval, interval_cos, interval_sin

comptime I = RealInterval


def test_range_and_quarter_signs() raises:
    var top = inf[.float64]()
    var tiny = bitcast[.float64](UInt64(1))
    var below = nextafter(Float64(1), Float64(0))
    assert_true(interval_cos(I()).is_empty())
    assert_true(interval_cos(I(0)) == I(1))
    assert_true(interval_cos(I(-tiny, tiny)) == I(below, 1))
    assert_true(interval_cos(I(tiny)) == I(below, 1))
    for a in [
        I.whole(),
        I(-top, -1),
        I(0, top),
        I(-100, 0),
        I(0, 6.29),
        I(-3.15, 3.15),
    ]:
        assert_true(interval_cos(a) == I(-1, 1))
    var h = Float64(pi) / 2
    var a = interval_cos(I(h))
    var b = interval_cos(I(nextafter(h, top)))
    assert_true(a.lower() > 0 and b.upper() < 0)
    assert_true(interval_cos(I(0, h)) == I(a.lower(), 1))
    assert_true(interval_cos(I(-h, h)) == I(a.lower(), 1))
    assert_true(interval_cos(I(2 * h)) == I(-1, -below))
    assert_true(interval_cos(I(h, 3 * h)) == I(-1, a.upper()))


def test_alternating_series() raises:
    for k in range(1, 33):
        var a = interval_cos(I(Float64(k) / 32))
        var d = BigInt(1)
        var p = BigInt(1)
        var power = BigInt(1)
        for j in range(1, 21):
            var scale = BigInt(32 * j)
            power = power * BigInt(k)
            p = p * scale
            d = d * scale
            if (j & 1) == 0:
                p = p - power if j & 2 else p + power
            if j == 18 or j == 20:
                var end = a.lower() if j == 18 else a.upper()
                var lhs = BigInt(Int(end * Float64(1 << 60))) * d
                assert_true(lhs <= (p << 60) if j == 18 else lhs >= (p << 60))
        assert_equal(nextafter(a.lower(), Float64(1)), a.upper())


def test_wrapped_extrema_and_even_symmetry() raises:
    for k in range(-256, 257):
        var x = Float64(k) * Float64(pi)
        var whole = I(x - 0.125, x + 0.125)
        var a = interval_cos(whole)
        assert_true(a.contains(Float64(-1 if k & 1 else 1)))
        assert_true(interval_cos(-whole) == a)
        assert_true(a.upper() - a.lower() < 0.008)
        var opening = I(x + 0.125, x + 6.125)
        var b = interval_cos(opening)
        if k & 1:
            assert_true(b.upper() == 1 and b.lower() > -1)
        else:
            assert_true(b.upper() < 1 and b.lower() == -1)
        assert_true(interval_cos(-opening) == b)


def test_stdlib_and_pythagorean_identity() raises:
    for k in range(2047):
        var x = bitcast[.float64]((UInt64(k) << 52) | UInt64(0xFEB01AE239678))
        var a = interval_cos(I(x))
        var b = interval_sin(I(x))
        assert_true(a == interval_cos(I(-x)))
        assert_true(a.is_subset(I(-1, 1)) and not a.is_empty())
        assert_true(a.upper() - a.lower() <= 3e-16)
        assert_true(abs(a.upper() - cos(x)) < 3e-15)
        assert_true((a.square() + b.square()).contains(1))
    var big = Float64.max_finite
    var point = interval_cos(I(big))
    assert_true(point.lower() > -1 and point.upper() < -0.999)
    assert_true(interval_cos(I(nextafter(big, Float64(0)), big)) == I(-1, 1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
