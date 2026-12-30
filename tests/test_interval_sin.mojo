"""Exact angle constants, rational enclosures and all exponent fields."""

from std.builtin.globals import global_constant
from std.math import abs, inf, pi, sin, nextafter
from std.memory import bitcast
from std.testing import TestSuite, assert_true, assert_equal
from datastructures import BigInt, RealInterval, interval_sin
from datastructures.interval_elementary import _TWO_OVER_PI, _HALF_PI

comptime I = RealInterval


def _atan_reciprocal(q: Int, n: Int) raises -> BigInt:
    var unit = BigInt(1) << 1408
    var d = BigInt(q)
    var s = BigInt()
    for i in range(n):
        var term = unit // (BigInt(2 * i + 1) * d)
        s = s - term if i & 1 else s + term
        d = d * BigInt(q * q)
    return s^


def test_angle_constants() raises:
    # Each term loses < 1 unit and each alternating tail is < 1.
    var p = BigInt(16) * _atan_reciprocal(5, 320) - BigInt(
        4
    ) * _atan_reciprocal(239, 100)
    var lo = p - BigInt(8192)
    var hi = p + BigInt(8192)
    var half = (BigInt(Int(_HALF_PI >> 64)) << 64) + BigInt.from_unsigned(
        UInt64(_HALF_PI)
    )
    assert_true((lo >> 1297) == half)
    assert_true((hi >> 1297) == half)
    ref words = global_constant[_TWO_OVER_PI]()
    var inv = BigInt()
    for i in range(len(words) - 1, -1, -1):
        inv = (inv << 64) + BigInt.from_unsigned(words[i])
    var scale = BigInt(1) << 2689
    assert_true(inv * hi <= scale)
    assert_true((inv + BigInt(1)) * lo > scale)


def test_alternating_series() raises:
    for k in range(1, 33):
        var a = interval_sin(I(Float64(k) / 32))
        var p = BigInt()
        var d = BigInt(1)
        var power = BigInt(1)
        for j in range(1, 22):
            var scale = BigInt(32 * j)
            power = power * BigInt(k)
            p = p * scale
            d = d * scale
            if j & 1:
                p = p - power if j & 2 else p + power
            if j == 19 or j == 21:
                var end = a.lower() if j == 19 else a.upper()
                var lhs = BigInt(Int(end * Float64(1 << 60))) * d
                assert_true(lhs <= (p << 60) if j == 19 else lhs >= (p << 60))
        assert_equal(nextafter(a.lower(), Float64(1)), a.upper())


def test_range_and_tiny() raises:
    var top = inf[.float64]()
    var tiny = bitcast[.float64](UInt64(1))
    assert_true(interval_sin(I()).is_empty())
    assert_true(interval_sin(I(-0.0)) == I(0))
    assert_true(interval_sin(I(tiny)) == I(0, tiny))
    assert_true(interval_sin(I(-tiny)) == I(-tiny, 0))
    assert_true(interval_sin(I(-tiny, tiny)) == I(-tiny, tiny))
    for a in [
        I.whole(),
        I(-top, 0),
        I(1, top),
        I(-3, 4),
        I(-Float64.max_finite, Float64.max_finite),
        I(-3.15, 3.15),
    ]:
        assert_true(interval_sin(a) == I(-1, 1))
    var h = Float64(pi) / 2
    assert_true(interval_sin(I(0, h)) == I(0, 1))
    assert_true(interval_sin(I(-h, 0)) == I(-1, 0))
    assert_true(interval_sin(I(2 * h)).lower() > 0)
    assert_true(interval_sin(I(nextafter(2 * h, top))).upper() < 0)


def test_extrema_and_symmetry() raises:
    for k in range(-257, 258, 2):
        var x = Float64(pi) * Float64(k) / 2
        var near = I(x - 2e-12, x + 2e-12)
        var a = interval_sin(near)
        assert_true(a.contains(Float64(1 if (k & 3) == 1 else -1)))
        assert_true(a.upper() - a.lower() < 1e-14)
        var b = I(x + 0.125, x + 0.25)
        var y = interval_sin(b)
        assert_true(y.upper() < 1 and y.lower() > -1)
        assert_true(interval_sin(-b) == -y)
        assert_true(
            y == interval_sin(I(b.lower())).hull(interval_sin(I(b.upper())))
        )


def test_stdlib_and_wide_reduction() raises:
    for k in range(2047):
        var x = bitcast[.float64]((UInt64(k) << 52) | UInt64(0x876543210FEDC))
        var a = interval_sin(I(x))
        assert_true(interval_sin(I(-x)) == -a)
        assert_true(a.is_subset(I(-1, 1)) and not a.is_empty())
        assert_true(a.upper() - a.lower() <= 3e-16)
        assert_true(abs(a.lower() - sin(x)) < 3e-15)
    var big = Float64.max_finite
    var point = interval_sin(I(big))
    assert_true(point.lower() > 0.004 and point.upper() < 0.005)
    assert_true(interval_sin(I(nextafter(big, Float64(0)), big)) == I(-1, 1))


def test_close_to_nonzero_turns() raises:
    for j in [25, 29, 50, 58, 116, 232, 464]:
        var x = Float64(j) * Float64(pi)
        var a = interval_sin(I(x))
        assert_true(0 < abs(a.lower()) < 2e-15)
        assert_equal(nextafter(a.lower(), Float64(1)), a.upper())
        assert_true(interval_sin(I(-x)) == -a)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
