"""Exact rational and range tests for the real interval exponential."""

from std.math import exp, inf, nextafter
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import BigInt, RealInterval, interval_exp
from datastructures.interval_elementary import _LOG2

comptime I = RealInterval


def test_reduction_constant() raises:
    # 2 atanh(1/3) using 64 exact rational terms. At scale 2^192
    # every floor loses less than one unit and the tail is < 1 unit.
    var q = BigInt(1) << 192
    var d = BigInt(3)
    var s = BigInt()
    for j in range(64):
        s = s + (q + q) // (BigInt(2 * j + 1) * d)
        d = d * BigInt(9)
    var actual = (BigInt(Int(_LOG2 >> 64)) << 64) + BigInt.from_unsigned(
        UInt64(_LOG2)
    )
    assert_true((s >> 80) == actual)
    assert_true(((s + BigInt(65)) >> 80) == actual)


def test_taylor_bounds_with_exact_denominators() raises:
    for k in range(1, 33):
        # For t=k/32, p/d=sum(t^j/j!, j=0..40).
        # The omitted positive tail is bounded by the last term.
        var p = BigInt(1)
        var d = BigInt(1)
        var power = BigInt(1)
        for j in range(1, 41):
            power = power * BigInt(k)
            var scale = BigInt(32 * j)
            p = p * scale + power
            d = d * scale
        var t = Float64(k) / 32
        var a = interval_exp(I(t))
        var b = interval_exp(I(-t))
        var q = Float64(1 << 56)
        assert_true(BigInt(Int(a.lower() * q)) * d <= (p << 56))
        assert_true(BigInt(Int(a.upper() * q)) * d >= ((p + power) << 56))
        assert_true(BigInt(Int(b.lower() * q)) * (p + power) <= (d << 56))
        assert_true(BigInt(Int(b.upper() * q)) * p >= (d << 56))
        assert_equal(nextafter(a.lower(), Float64(4)), a.upper())
        assert_equal(nextafter(b.lower(), Float64(4)), b.upper())


def test_range_boundaries() raises:
    var top = inf[.float64]()
    var tiny = bitcast[.float64](UInt64(1))
    assert_true(interval_exp(I()).is_empty())
    assert_true(interval_exp(I(-0.0)) == I(1))
    assert_true(interval_exp(I.whole()) == I(0, top))
    assert_true(interval_exp(I(-top, 0)) == I(0, 1))
    assert_true(interval_exp(I(0, top)) == I(1, top))
    assert_true(
        interval_exp(I(-tiny, tiny))
        == I(nextafter(Float64(1), Float64(0)), nextafter(Float64(1), top))
    )
    assert_true(interval_exp(I(-Float64.max_finite, -746)) == I(0, tiny))
    assert_true(interval_exp(I(-745)) == I(0, tiny))
    assert_true(interval_exp(I(-744)) == I(tiny, tiny + tiny))
    assert_true(
        interval_exp(I(710, Float64.max_finite)) == I(Float64.max_finite, top)
    )
    assert_true(interval_exp(I(709)).upper() < top)


def test_stdlib_and_monotonicity() raises:
    var prev = I(0)
    for k in range(-5600, 5673):
        var x = Float64(k) / 8
        var y = interval_exp(I(x))
        var comparison = exp(x)
        assert_true(prev.upper() < y.lower())
        assert_true(y.upper() <= nextafter(y.lower(), inf[.float64]()))
        assert_true(
            y.lower() <= comparison * (1 + 2e-15)
            and y.upper() >= comparison * (1 - 2e-15)
        )
        if k > -5600:
            assert_true(
                interval_exp(I(x - 0.125, x)) == I(prev.lower(), y.upper())
            )
        prev = y


def test_near_one_crossings() raises:
    # e^(-s-s²/2) is above 1-s. For the next smaller s,
    # -s minus one input ulp crosses below 1-s.
    var s = 1 / Float64(1 << 51)
    var a = interval_exp(I(-nextafter(s, Float64(1))))
    assert_equal(a.lower(), 1 - s)
    assert_equal(a.upper(), nextafter(1 - s, Float64(1)))
    s /= 2
    var b = interval_exp(I(-nextafter(s, Float64(1))))
    assert_equal(b.upper(), 1 - s)
    assert_equal(b.lower(), nextafter(1 - s, Float64(0)))
    var c = interval_exp(I(nextafter(s, Float64(1))))
    assert_equal(c.lower(), 1 + s)
    assert_equal(c.upper(), nextafter(1 + s, Float64(2)))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
