"""Even symmetry and the minimum inside an interval crossing zero."""

from std.math import inf, nextafter, cosh, abs
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import RealInterval, interval_cosh, BigInt
from hyperbolic_model import series

comptime I = RealInterval


def test_series() raises:
    for k in range(1, 33):
        var _, p, den, power = series(k)
        var a = interval_cosh(I(Float64(k) / 32))
        var q = Float64(1 << 60)
        assert_true(BigInt(Int(a.lower() * q)) * den <= p << 60)
        assert_true(BigInt(Int(a.upper() * q)) * den >= (p + power) << 60)
        assert_equal(nextafter(a.lower(), Float64(2)), a.upper())


def test_extremes() raises:
    var top = inf[.float64]()
    var tiny = bitcast[.float64](UInt64(1))
    assert_true(interval_cosh(I()).is_empty())
    assert_true(interval_cosh(I(0)) == I(1))
    assert_true(interval_cosh(I.whole()) == I(1, top))
    assert_true(
        interval_cosh(I(-tiny, tiny)) == I(1, nextafter(Float64(1), top))
    )
    assert_true(interval_cosh(I(-top, -711)) == I(Float64.max_finite, top))
    assert_true(
        interval_cosh(I(711, Float64.max_finite)) == I(Float64.max_finite, top)
    )
    assert_true(interval_cosh(I(710)).upper() < top)
    var x = interval_cosh(I(1))
    assert_true(interval_cosh(I(-top, -1)) == I(x.lower(), top))
    assert_true(interval_cosh(I(1, top)) == I(x.lower(), top))


def test_reflection_and_minimum() raises:
    for k in range(1, 8193):
        var x = Float64(k) / 16
        var a = interval_cosh(I(x))
        var b = interval_cosh(I(-x, -x / 2))
        assert_true(a == interval_cosh(I(-x)))
        assert_equal(nextafter(a.lower(), inf[.float64]()), a.upper())
        assert_true(abs(cosh(x) - a.lower()) <= a.upper() * 2e-15)
        assert_true(b == I(interval_cosh(I(x / 2)).lower(), a.upper()))
        assert_true(b == interval_cosh(I(x / 2, x)))
        assert_true(interval_cosh(I(-x, x / 2)) == I(1, a.upper()))
        assert_true(interval_cosh(I(-x / 2, x)) == I(1, a.upper()))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
