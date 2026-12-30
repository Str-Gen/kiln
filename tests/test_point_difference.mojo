"""Differences are linear quantities in the left coordinate's tick."""

from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import AffineUnit, Rational, RationalError, BigRational
from affine_model import Celsius, Fahrenheit, Kelvin, Station, Meter, M


def test_temperature_deltas() raises:
    var hot = Celsius.Point(Rational(100))
    var cool = Fahrenheit.Point(Rational(32))
    var a: Celsius.Delta = hot - cool
    var b: Fahrenheit.Delta = cool - hot
    assert_equal(a.value(), Rational(100))
    assert_equal(b.value(), Rational(-180))
    assert_true(a == -b)
    assert_equal((hot - hot).value(), Rational())
    assert_equal((hot - hot.to(Kelvin())).value(), Rational())
    assert_equal((cool.to(Celsius()) - hot).value(), Rational(-100))


def test_coherent_model() raises:
    comptime B = AffineUnit[M, 17, 31, 9, 13]
    for i in range(-175, 176):
        var x = Station.Point(Rational(Int64(i * 71), 97))
        var y = B.Point(Rational(Int64(i * 17 - 19), 53))
        var v = (x - y).to(Meter()).value()
        var a = BigRational(i * 71, 97) * BigRational(3, 2) - BigRational(7, 3)
        var b = BigRational(i * 17 - 19, 53) * BigRational(
            17, 31
        ) + BigRational(9, 13)
        assert_equal(
            BigRational(Int(v.numerator()), Int(v.denominator())), a - b
        )
        assert_true(x - y == -(y - x))


def test_cancellation_and_overflow() raises:
    comptime Base = AffineUnit[M]
    comptime Giant = AffineUnit[M, Int.max]
    var x = Base.Point(Rational(Int64.max))
    var y = Giant.Point(Rational(2))
    with assert_raises(error=RationalError.overflow):
        _ = y.to(Base())
    assert_equal((x - y).value(), Rational(-Int64.max))
    assert_equal((y - x).value(), Rational(1))
    comptime Other = AffineUnit[M, 1, 1, Int.max]
    var high = Other.Point(Rational(Int64.max))
    assert_equal((x - high).value(), Rational(-Int64.max))
    var low = Base.Point(Rational(Int64.min))
    with assert_raises(error=RationalError.overflow):
        _ = x - low
    with assert_raises(error=RationalError.overflow):
        _ = low - high
    assert_equal(x.value(), Rational(Int64.max))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
