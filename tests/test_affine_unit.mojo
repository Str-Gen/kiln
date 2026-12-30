"""Canonical affine metadata, typed points and representation."""

from std.testing import TestSuite, assert_equal, assert_true, assert_false
from std.sys import size_of
from datastructures import (
    AffineUnit,
    ExactUnit,
    Rational,
    StaticRatio,
    Dimension,
)
from affine_model import S, K, M, Celsius, Fahrenheit, Kelvin, Station, Meter


def test_canonical_types() raises:
    comptime Other = AffineUnit[K, -10, -18, -91934, -360]
    comptime assert Other == Fahrenheit
    comptime assert Other.Point == Fahrenheit.Point
    comptime assert Other.Dim == K
    comptime assert Other.Scale == StaticRatio[5, 9]
    comptime assert Other.Origin == StaticRatio[45967, 180]
    comptime assert Other.Delta == ExactUnit[K, 5, 9].Quantity
    comptime assert Kelvin.Delta == Celsius.Delta
    comptime assert Kelvin.Point != Celsius.Point
    comptime assert Meter.Quantity != Station.Point
    comptime assert AffineUnit[M, 1, 1, 0, Int.min] == AffineUnit[M]
    var p: Fahrenheit.Point = Other().point(Rational(32))
    assert_equal(p.value(), Rational(32))
    assert_equal(size_of[Other.Point](), size_of[Rational]())
    assert_equal(size_of[Other](), 0)


def test_same_coordinate_order() raises:
    var a = Station().point(Rational(-1, 3))
    var b = Station.Point(Rational(2, 7))
    var c = Station.Point(Rational(-2, 6))
    assert_true(a == c and a <= b and b > a)
    assert_false(b < a or b == c)
    assert_equal(a.value(), Rational(-1, 3))
    assert_equal(String(a), "-1/3 [3/2 m @ -7/3]")
    assert_equal(String(Kelvin()), "K @ 0")


def test_extreme_and_derived_units() raises:
    comptime Speed = Dimension[S, -1, 1]
    comptime Reading = AffineUnit[Speed, Int.max, 2, Int.min, 1]
    comptime assert Reading.Origin.numerator == Int.min
    var x = Reading().point(Rational(Int64.min))
    var y = Reading.Point(Rational(Int64.max))
    assert_true(x < y)
    assert_equal(x.value(), Rational(Int64.min))
    assert_equal(y.value(), Rational(Int64.max))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
