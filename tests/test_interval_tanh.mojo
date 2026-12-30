"""Rational ratio bounds and saturation for interval hyperbolic tangent."""

from std.math import inf, nextafter, tanh, abs
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import RealInterval, interval_tanh, BigInt
from hyperbolic_model import series

comptime I = RealInterval


def test_series_ratio() raises:
    for k in range(1, 33):
        var odd, even, _, tail = series(k)
        var a = interval_tanh(I(Float64(k) / 32))
        var q = Float64(1 << 60)
        assert_true(BigInt(Int(a.lower() * q)) * (even + tail) <= odd << 60)
        assert_true(BigInt(Int(a.upper() * q)) * even >= (odd + tail) << 60)
        assert_equal(nextafter(a.lower(), Float64(2)), a.upper())


def test_extremes() raises:
    var top = inf[.float64]()
    var tiny = bitcast[.float64](UInt64(1))
    var below = nextafter(Float64(1), Float64(0))
    assert_true(interval_tanh(I()).is_empty())
    assert_true(interval_tanh(I(-0.0)) == I(0))
    assert_true(interval_tanh(I.whole()) == I(-1, 1))
    assert_true(interval_tanh(I(-tiny, tiny)) == I(-tiny, tiny))
    assert_true(interval_tanh(I(tiny)) == I(0, tiny))
    assert_true(interval_tanh(I(20, top)) == I(below, 1))
    assert_true(interval_tanh(I(-top, -20)) == I(-1, -below))
    assert_true(interval_tanh(I(19)) == I(below, 1))
    assert_true(interval_tanh(I(18)).upper() < 1)
    assert_true(interval_tanh(I(Float64.max_finite)) == I(below, 1))


def test_grid_and_stdlib() raises:
    var prev = Float64(0)
    for k in range(1, 8193):
        var x = Float64(k) / 256
        var a = interval_tanh(I(x))
        assert_true(a.lower() >= prev)
        assert_true(a.upper() <= 1)
        assert_true(a == -interval_tanh(I(-x)))
        assert_equal(nextafter(a.lower(), Float64(2)), a.upper())
        assert_true(abs(tanh(x) - a.lower()) <= a.upper() * 2e-15)
        assert_true(
            interval_tanh(I(-x, 2 * x))
            == I(-a.upper(), interval_tanh(I(2 * x)).upper())
        )
        prev = a.lower()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
