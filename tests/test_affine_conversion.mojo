"""Exact absolute conversions with offset cancellation."""

from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import AffineUnit, Rational, RationalError, BigRational
from affine_model import Celsius, Fahrenheit, Kelvin, Station, M


def test_temperature_coordinates() raises:
    for c in [-400, -273, -40, 0, 20, 37, 100, 1000]:
        var x = Celsius.Point(Rational(Int64(c)))
        var f: Fahrenheit.Point = x.to(Fahrenheit())
        assert_equal(f.value(), Rational(Int64(9 * c + 160), 5))
        assert_equal(f.to(Celsius()), x)
        assert_equal(x.to(Kelvin()).value(), Rational(Int64(20 * c + 5463), 20))
        assert_equal(f.to(Kelvin()), x.to(Kelvin()))
    var zero = Kelvin.Point(Rational())
    assert_equal(zero.to(Fahrenheit()).value(), Rational(-45967, 100))
    assert_equal(zero.to(Celsius()).value(), Rational(-5463, 20))
    assert_equal(Fahrenheit().convert(Rational(32), Celsius()), Rational())


def test_independent_rational_model() raises:
    comptime B = AffineUnit[M, 17, 31, 9, 13]
    for i in range(-257, 258):
        var x = Rational(Int64(i * 7919), Int64(i * i + 1))
        var p = Station().point(x)
        var q = p.to(B())
        var r = BigRational(i * 7919, i * i + 1)
        var expected = (
            r * BigRational(3, 2) - BigRational(7, 3) - BigRational(9, 13)
        ) * BigRational(31, 17)
        var y = q.value()
        assert_equal(
            BigRational(Int(y.numerator()), Int(y.denominator())), expected
        )
        assert_equal(q.to(Station()), p)


def test_overwide_intermediates() raises:
    comptime Base = AffineUnit[M]
    comptime Large = AffineUnit[M, Int.max, 1, -Int.max]
    var x = Large.Point(Rational(2))
    assert_equal(x.to(Base()).value(), Rational(Int64.max))
    assert_equal(x.to(Base()).to(Large()), x)
    comptime Low = AffineUnit[M, 1, 1, Int.min]
    comptime High = AffineUnit[M, 1, 1, Int.max]
    var y = Low.Point(Rational(Int64.max))
    assert_equal(y.to(High()).value(), Rational(Int64.min))
    assert_equal(y.to(High()).to(Low()), y)
    comptime Tiny = AffineUnit[M, 1, Int.max, Int.min]
    var z = Tiny.Point(Rational(5, 7))
    assert_equal(z.to(Tiny()), z)
    with assert_raises(error=RationalError.overflow):
        _ = Large.Point(Rational(3)).to(Base())
    with assert_raises(error=RationalError.overflow):
        _ = z.to(Base())
    assert_equal(x.value(), Rational(2))


def test_two_stage_reduction() raises:
    comptime Base = AffineUnit[M]
    comptime Mix = AffineUnit[M, 96, 7, -12, 35]
    # First reduce with the input denominator, then the common coefficient.
    for i in range(-120, 121):
        for d in [1, 2, 5, 6, 8, 24, 35, 91, 96, 192]:
            var x = Mix.Point(Rational(Int64(i), Int64(d)))
            var y = x.to(Base())
            assert_equal(
                y.value(), Rational(Int64(480 * i - 12 * d), Int64(35 * d))
            )
            assert_equal(y.to(Mix()), x)
    comptime Large = AffineUnit[M, Int.max, 1, Int.max]
    var t = Large.Point(Rational(Int64.min, Int64.max))
    assert_equal(t.to(Base()).value(), Rational(-1))
    assert_equal(t.to(Base()).to(Large()), t)
    with assert_raises(error=RationalError.overflow):
        _ = Large.Point(Rational(Int64.max - 1, Int64.max)).to(Base())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
