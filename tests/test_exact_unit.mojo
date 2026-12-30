"""Exact scaled unit conversion, including wide ratios and signed minima."""

from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    DimensionSystem,
    DimensionBase,
    Dimension,
    ExactUnit,
    UnitCountError,
    StaticRatio,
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
comptime Meter = ExactUnit[L]
comptime Foot = ExactUnit[L, 381, 1250]
comptime Inch = ExactUnit[L, 127, 5000]


def test_normalized_units() raises:
    comptime assert ExactUnit[L, 762, 2500] == Foot
    comptime assert ExactUnit[L, -381, -1250] == Foot
    comptime assert Foot.Scale == StaticRatio[381, 1250]
    comptime assert Meter.Dim == Dimension[S, 1, 0]
    assert_equal(String(Meter()), "m")
    assert_equal(String(Foot()), "381/1250 m")
    assert_equal(Foot().convert(Rational(1), Inch()), Rational(12))
    assert_equal(Inch().convert(Rational(-48), Foot()), Rational(-4))
    assert_equal(Meter().convert(Rational(381), Foot()), Rational(1250))
    assert_equal(Foot().convert(Rational(5, 7), Meter()), Rational(381, 1750))
    assert_equal(
        Meter().convert(Rational(Int64.min), Meter()), Rational(Int64.min)
    )


def test_derived_and_dimensionless() raises:
    comptime V = type_of(S.Base[Length]() / S.Base[Time]())
    comptime Kmh = ExactUnit[V, 1000, 3600]
    comptime Ms = ExactUnit[Dimension[S, 1, -1]]
    assert_equal(Kmh().convert(Rational(90), Ms()), Rational(25))
    assert_equal(Ms().convert(Rational(1), Kmh()), Rational(18, 5))
    assert_equal(String(Kmh()), "5/18 m s^-1")
    comptime Percent = ExactUnit[S.Scalar, 1, 100]
    assert_equal(
        Percent().convert(Rational(25), ExactUnit[S.Scalar]()), Rational(1, 4)
    )


def test_overwide_ratio_cancels() raises:
    comptime A = ExactUnit[L, Int.max]
    comptime B = ExactUnit[L, 1, Int.max]
    var big = Rational(Int64.max)
    var small = Rational(1, Int64.max)
    assert_equal(A().convert(small, B()), big)
    assert_equal(B().convert(big, A()), small)
    assert_equal(A().convert(Rational(), B()), Rational())
    assert_equal(B().convert(Rational(), A()), Rational())
    with assert_raises(error=RationalError.overflow):
        _ = A().convert(Rational(1), B())
    with assert_raises(error=RationalError.overflow):
        _ = B().convert(Rational(1), A())
    comptime X = ExactUnit[L, 1 << 32]
    comptime Y = ExactUnit[L, 1, 1 << 31]
    assert_equal(X().convert(Rational(-1), Y()), Rational(Int64.min))
    assert_equal(Y().convert(Rational(Int64.min), X()), Rational(-1))
    with assert_raises(error=RationalError.overflow):
        _ = X().convert(Rational(1), Y())
    with assert_raises(error=RationalError.overflow):
        _ = Y().convert(Rational(-1), X())


def test_both_ratio_terms_wide() raises:
    comptime A = ExactUnit[L, Int.max, Int.max - 1]
    comptime B = ExactUnit[L, 19, 23]
    var x = Rational(Int64.max - 1, Int64.max)
    var y = Rational(23, 19)
    assert_equal(A().convert(x, B()), y)
    assert_equal(A().convert(-x, B()), -y)
    assert_equal(B().convert(y, A()), x)
    with assert_raises(error=RationalError.overflow):
        _ = A().convert(Rational(1), B())
    with assert_raises(error=RationalError.overflow):
        _ = B().convert(Rational(1), A())


def test_independent_scale_model() raises:
    var s = UInt64(20261230)
    comptime for p in [1, 3, 7, 1250]:
        comptime for q in [2, 19, 381]:
            comptime A = ExactUnit[L, p, q]
            comptime B = ExactUnit[L, q, p]
            for _ in range(129):
                s = s * 6364136223846793005 + 1442695040888963407
                var n = Int(s % 2000001) - 1000000
                var d = 1 + Int((s >> 32) % 997)
                var x = Rational(Int64(n), Int64(d))
                var y = A().convert(x, B())
                var expected = (
                    BigRational(n, d) * BigRational(p, q) / BigRational(q, p)
                )
                assert_equal(Int(y.numerator()), expected.numerator().to_int())
                assert_equal(
                    Int(y.denominator()), expected.denominator().to_int()
                )
                assert_equal(B().convert(y, A()), x)


def _whole[w: Int](src: ImmSpan[Int64, _]) raises:
    comptime A = ExactUnit[L, 7]
    comptime B = ExactUnit[L, 3]
    var before = List[Int64](length=len(src) + 2, fill=31)
    var output = before.copy()
    var expected = before.copy()
    var failure: Optional[UnitCountError] = None
    for i in range(len(src)):
        var numerator = Int128(src[i]) * 7
        if numerator % 3:
            failure = UnitCountError.inexact(i)
            break
        var q = numerator // 3
        if q < Int128(Int64.min) or q > Int128(Int64.max):
            failure = UnitCountError.overflow(i)
            break
        expected[i + 1] = Int64(q)
    if failure:
        with assert_raises(error=failure.value()):
            A().convert_counts[w](src, B(), Span(output)[1 : 1 + len(src)])
        assert_equal(output, before)
    else:
        A().convert_counts[w](src, B(), Span(output)[1 : 1 + len(src)])
        assert_equal(output, expected)


def test_integral_batches_and_first_failure() raises:
    var s = List[Int64](length=70, fill=0)
    for i in range(len(s)):
        s[i] = Int64(3 * (i - 25))
    for n in range(66):
        comptime for w in [1, 2, 4, 8, 16]:
            _whole[w](ImmSpan(s)[1 : 1 + n])
    for i in range(65):
        var t = s.copy()
        t[i + 1] = Int64.max - 1 if i % 2 else Int64.min
        t[i + 2] = 4
        comptime for w in [1, 2, 4, 8, 16]:
            _whole[w](ImmSpan(t)[1:67])
    var dest = List[Int64](length=2, fill=42)
    with assert_raises(error=UnitCountError.length_mismatch()):
        Meter().convert_counts[4](ImmSpan(s), Foot(), Span(dest))
    assert_equal(dest[0], 42)
    assert_equal(dest[1], 42)


def test_integral_batch_limits() raises:
    comptime X = ExactUnit[L, 1 << 32]
    comptime Y = ExactUnit[L, 1, 1 << 31]
    comptime A = ExactUnit[L, Int.max]
    comptime B = ExactUnit[L, 1, Int.max]
    var a: List[Int64] = [0, -1, -1, 0, 0]
    var b = List[Int64](length=5, fill=0)
    var c = b.copy()
    comptime for w in [1, 2, 4, 8, 16]:
        X().convert_counts[w](ImmSpan(a), Y(), Span(b))
        assert_equal(b[1], Int64.min)
        Y().convert_counts[w](ImmSpan(b), X(), Span(c))
        assert_equal(c, a)
        with assert_raises(error=UnitCountError.overflow(1)):
            A().convert_counts[w](ImmSpan(a), B(), Span(c))
        with assert_raises(error=UnitCountError.inexact(1)):
            B().convert_counts[w](ImmSpan(a), A(), Span(c))
        assert_equal(c, a)
        var endpoints: List[Int64] = [Int64.min, Int64.max, -1, 1, 0]
        Meter().convert_counts[w](ImmSpan(endpoints), Meter(), Span(c))
        assert_equal(c, endpoints)


def test_default_batch() raises:
    var feet: List[Int64] = [0, -1, 1, 7, 9]
    var inches = List[Int64](length=5, fill=0)
    Foot().convert_counts(ImmSpan(feet), Inch(), Span(inches))
    var expected: List[Int64] = [0, -12, 12, 84, 108]
    assert_equal(inches, expected)
    feet[3] = Int64.max
    with assert_raises(error=UnitCountError.overflow(3)):
        Foot().convert_counts(ImmSpan(feet), Inch(), Span(inches))
    assert_equal(inches, expected)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
