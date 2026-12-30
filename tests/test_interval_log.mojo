"""Exact bounds near one, domain cuts and binary64 exponents."""

from std.math import abs, inf, log, nextafter
from std.memory import bitcast
from std.testing import TestSuite, assert_true, assert_equal
from datastructures import BigInt, RealInterval, interval_exp, interval_log

comptime I = RealInterval


def test_restricted_domain() raises:
    var top = inf[.float64]()
    var tiny = bitcast[.float64](UInt64(1))
    for x in [I(), I(-top, 0), I(-1), I(-0.0), I(-100, -tiny)]:
        assert_true(interval_log(x).is_empty())
    assert_true(interval_log(I.whole()) == I.whole())
    assert_true(interval_log(I(-10, 1)) == I(-top, 0))
    assert_true(interval_log(I(0, 1)) == I(-top, 0))
    assert_true(interval_log(I(1, top)) == I(0, top))
    assert_true(interval_log(I(1)) == I(0))
    var tiny_log = interval_log(I(tiny))
    assert_true(interval_log(I(-1, tiny)) == I(-top, tiny_log.upper()))
    assert_true(tiny_log.lower() > -745 and tiny_log.upper() < -744)
    var large = interval_log(I(Float64.max_finite))
    assert_true(large.lower() > 709 and large.upper() < 710)


def test_one_neighbors() raises:
    var hi = Float64(1 << 52)
    var p = 1 / hi
    var m = -p / 2
    assert_true(interval_log(I(1 + p)) == I(nextafter(p, Float64(0)), p))
    assert_true(interval_log(I(1 + m)) == I(nextafter(m, Float64(-1)), m))
    var y = interval_log(I(1 + m, 1 + p))
    assert_equal(y.lower(), nextafter(m, Float64(-1)))
    assert_equal(y.upper(), p)


def test_alternating_series() raises:
    # Rational log(1+k/64) brackets from successive partial sums.
    for k in range(1, 17):
        var t = BigInt(k)
        var p = BigInt()
        var d = BigInt(1)
        var n = BigInt(1)
        # At step j the denominator is 64^j j! and n is k^j (j-1)!.
        for j in range(1, 42):
            n = n * t
            var scale = BigInt(64 * j)
            p = p * scale + (n.copy() if j & 1 else -n)
            d = d * scale
            n = n * BigInt(j)
            if j >= 40:
                var a = interval_log(I(1 + Float64(k) / 64))
                var end = a.lower() if j == 40 else a.upper()
                var lhs = BigInt(Int(end * Float64(1 << 60))) * d
                assert_true(lhs <= (p << 60) if j == 40 else lhs >= (p << 60))


def test_all_binary_exponents() raises:
    var prev = I(-1000)
    for k in range(-1074, 1024):
        var bits = (
            UInt64(1) << UInt64(k + 1074) if k
            < -1022 else UInt64(k + 1023) << 52
        )
        var x = bitcast[.float64](bits)
        var a = interval_log(I(x))
        assert_true(prev.upper() < a.lower())
        assert_true(a.upper() <= nextafter(a.lower(), inf[.float64]()))
        assert_true(interval_exp(a).contains(x))
        assert_true(abs(a.lower() - log(x)) <= 2e-15 * (1 + abs(a.upper())))
        prev = a


def test_normalization_and_nested_hulls() raises:
    for k in range(1, 4097):
        var x = Float64(k) / 1024
        var y = x + 1 / Float64(1024)
        var a = interval_log(I(x))
        var b = interval_log(I(y))
        assert_true(interval_log(I(x, y)) == I(a.lower(), b.upper()))
        assert_true(abs(a.upper() - log(x)) <= 2e-15 * (1 + abs(a.lower())))
        assert_true(a.upper() < b.lower())
        assert_true(interval_exp(a).contains(x))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
