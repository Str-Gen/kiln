"""A point translated by a linear displacement retains its origin."""

from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    AffineUnit,
    ExactUnit,
    Rational,
    RationalError,
    BigRational,
)
from affine_model import Celsius, Fahrenheit, Kelvin, Station, Meter, M


def test_displacement_units() raises:
    var start = Celsius.Point(Rational(20))
    var rise = Fahrenheit.Delta(Rational(9))
    var end: Celsius.Point = start + rise
    assert_equal(end.value(), Rational(25))
    assert_equal(rise + start, end)
    assert_equal(end - rise, start)
    assert_equal(end - start, Celsius.Delta(Rational(5)))
    assert_equal((end.to(Fahrenheit()) - rise).value(), Rational(68))
    assert_equal(start.value(), Rational(20))
    assert_equal(rise.value(), Rational(9))


def test_reconstruction() raises:
    comptime B = AffineUnit[M, 17, 31, 9, 13]
    for i in range(-175, 176):
        var x = Station.Point(Rational(Int64(i * 71), 97))
        var y = B.Point(Rational(Int64(i * 17 - 19), 53))
        assert_equal(y + (x - y), x.to(B()))
        assert_equal(x - (x - y), y.to(Station()))
        var delta = Meter.Quantity(Rational(Int64(i * 7), 23))
        var z = x + delta
        var reading = z.value()
        var expected = BigRational(i * 71, 97) + BigRational(
            i * 7, 23
        ) * BigRational(2, 3)
        assert_equal(
            BigRational(Int(reading.numerator()), Int(reading.denominator())),
            expected,
        )
        assert_equal(z - delta, x)


def test_overwide_delta_and_signed_minimum() raises:
    comptime U = AffineUnit[M, 1, 1, Int.min]
    comptime Huge = ExactUnit[M, Int.max]
    var big = Huge.Quantity(Rational(2))
    var p = U.Point(Rational(-Int64.max))
    var q = U.Point(Rational(Int64.max))
    assert_equal(p + big, q)
    assert_equal(q - big, p)
    var low = U.Point(Rational(Int64.min))
    var shift = Meter.Quantity(Rational(Int64.min))
    assert_equal((low - shift).value(), Rational())
    assert_equal((q + shift).value(), Rational(-1))
    with assert_raises(error=RationalError.overflow):
        _ = q + big
    with assert_raises(error=RationalError.overflow):
        _ = p - big
    with assert_raises(error=RationalError.overflow):
        _ = low + shift
    assert_equal(low.value(), Rational(Int64.min))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
