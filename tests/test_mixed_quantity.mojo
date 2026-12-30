"""Exact operations on quantities in distinct, compile-time units."""

from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from std.sys import size_of
from datastructures import (
    DimensionSystem,
    DimensionBase,
    Dimension,
    ExactUnit,
    Rational,
    RationalError,
    BigRational,
)


struct Length(DimensionBase):
    comptime symbol: StaticString = "m"


struct Time(DimensionBase):
    comptime symbol: StaticString = "s"


comptime S = DimensionSystem[Length, Time]
comptime L = S.Base[Length]
comptime T = S.Base[Time]
comptime Meter = ExactUnit[L]
comptime Foot = ExactUnit[L, 381, 1250]
comptime Inch = ExactUnit[L, 127, 5000]
comptime Second = ExactUnit[T]
comptime Minute = ExactUnit[T, 60]


def test_common_tick_and_readings() raises:
    var a = Foot().quantity(Rational(2))
    var b = Inch.Quantity(Rational(3))
    var length: Inch.Quantity = a + b
    assert_equal(length.value(), Rational(27))
    assert_equal((b + a).value(), Rational(27))
    assert_equal((a - b).value(), Rational(21))
    assert_equal((b - a).value(), Rational(-21))
    assert_equal(length.to(Foot()).value(), Rational(9, 4))
    assert_equal(length.to(Meter()).value(), Rational(3429, 5000))
    assert_equal(String(length), "27/1 [127/5000 m]")
    assert_equal(a.value(), Rational(2))
    assert_equal(b.value(), Rational(3))
    assert_equal(size_of[Foot.Quantity](), size_of[Rational]())
    assert_equal((-b).value(), Rational(-3))
    assert_equal((a - a).value(), Rational())


def test_cross_scale_order() raises:
    var a = Foot.Quantity(Rational(1))
    var b = Inch.Quantity(Rational(12))
    assert_true(a == b and b == a)
    assert_true(a <= b and b >= a)
    assert_false(a < b or a > b or a != b)
    var c = Inch.Quantity(Rational(11))
    assert_true(a > c and a >= c and c < a and c <= a and a != c)
    assert_true(-a < -c)
    assert_true(a > b - b)
    assert_equal(a.compare(c), 1)
    assert_equal(b.compare(a), 0)
    assert_equal(c.compare(a), -1)
    assert_true(a == a and a >= a and a <= a)


def test_typed_products_and_quotients() raises:
    var length = Foot.Quantity(Rational(2))
    var elapsed = Minute.Quantity(Rational(3))
    var speed = length / elapsed
    comptime Velocity = Dimension[S, 1, -1]
    comptime FeetPerMinute = ExactUnit[Velocity, 127, 25000]
    var expected: FeetPerMinute.Quantity = speed
    assert_equal(expected.value(), Rational(2, 3))
    assert_equal(speed.to(ExactUnit[Velocity]()).value(), Rational(127, 37500))
    var back: Foot.Quantity = speed * elapsed
    assert_equal(back, length)
    var plus = speed * elapsed + Inch.Quantity(Rational(1))
    assert_equal(plus.value(), Rational(25))
    assert_true(plus > Foot.Quantity(Rational(2)))
    var count = length / Inch.Quantity(Rational(6))
    assert_true(type_of(count).Dim.is_scalar())
    assert_equal(count.to(ExactUnit[S.Scalar]()).value(), Rational(4))
    var zero = Second.Quantity(Rational())
    with assert_raises(error=RationalError.division_by_zero):
        _ = length / zero


def test_cancellation_after_overwide_rescaling() raises:
    comptime m = Int.max
    comptime A = ExactUnit[L, m]
    comptime B = ExactUnit[L, m - 1]
    var high = Rational(Int64.max)
    var x = A.Quantity(high)
    var y = B.Quantity(high)
    assert_true(x > y)
    var r: Meter.Quantity = x - y
    assert_equal(r.value(), high)
    assert_equal((x + (-y)).value(), high)
    var part = Rational(Int64.max, Int64.max - 1)
    assert_equal((A.Quantity(part) - B.Quantity(part)).value(), part)
    with assert_raises(error=RationalError.overflow):
        _ = x + y
    with assert_raises(error=RationalError.overflow):
        _ = x.to(Meter())
    with assert_raises(error=RationalError.overflow):
        _ = -Meter.Quantity(Rational(Int64.min))
    var small = Rational(1, Int64.max)
    var bigger = Rational(1, Int64.max - 1)
    with assert_raises(error=RationalError.overflow):
        _ = Meter.Quantity(small) + Meter.Quantity(bigger)


def test_comparison_without_a_representable_common_unit() raises:
    comptime m = Int.max
    comptime A = ExactUnit[L, m, m - 1]
    comptime B = ExactUnit[L, m - 2, m - 3]
    var x = Rational(Int64.max, Int64.max - 1)
    assert_true(A.Quantity(x) < B.Quantity(x))
    assert_true(A.Quantity(-x) > B.Quantity(-x))
    var zero = Rational()
    assert_true(A.Quantity(zero) == B.Quantity(zero))


def test_wide_tick_and_signed_minimum() raises:
    comptime m = Int.max
    comptime Large = ExactUnit[L, m]
    comptime Small = ExactUnit[L, 1, m]
    var x = Large.Quantity(Rational(2, Int64.max))
    var y = Small.Quantity(Rational(Int64.max))
    var diff: Small.Quantity = x - y
    assert_equal(diff.value(), y.value())
    assert_equal((y - x).value(), -y.value())
    assert_true(x > y)
    var bottom = Meter.Quantity(Rational(Int64.min))
    var unit = Meter.Quantity(Rational(1))
    assert_equal((bottom - bottom).value(), Rational())
    assert_equal((bottom + unit).value(), Rational(-Int64.max))
    with assert_raises(error=RationalError.overflow):
        _ = bottom - unit
    with assert_raises(error=RationalError.overflow):
        _ = bottom * (-unit)
    with assert_raises(error=RationalError.overflow):
        _ = bottom / (-unit)


def test_independent_mixed_model() raises:
    comptime A = ExactUnit[L, 6, 35]
    comptime B = ExactUnit[L, 4, 21]
    comptime Tick = ExactUnit[L, 2, 105]
    var state = UInt64(20261230)
    for _ in range(1025):
        state = state * 6364136223846793005 + 1442695040888963407
        var n = Int(state % 50001) - 25000
        var d = 1 + Int((state >> 32) % 23)
        state = state * 6364136223846793005 + 1442695040888963407
        var m = Int(state % 50001) - 25000
        var e = 1 + Int((state >> 32) % 23)
        var a = A.Quantity(Rational(Int64(n), Int64(d)))
        var b = B.Quantity(Rational(Int64(m), Int64(e)))
        var x = BigRational(n * 9, d)
        var y = BigRational(m * 10, e)
        var total: Tick.Quantity = a + b
        var diff: Tick.Quantity = a - b
        var sum = x + y
        var delta = x - y
        assert_equal(Int(total.value().numerator()), sum.numerator().to_int())
        assert_equal(
            Int(total.value().denominator()), sum.denominator().to_int()
        )
        assert_equal(Int(diff.value().numerator()), delta.numerator().to_int())
        assert_equal(
            Int(diff.value().denominator()), delta.denominator().to_int()
        )
        assert_equal(a.compare(b), delta.sign())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
