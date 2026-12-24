"""Exact fractions against a simple cross-product model and std.math.gcd."""

from std.collections import Set
from std.math import gcd
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    Rational,
    FixedRational,
    RationalError,
    compare_rationals,
)


def _check(q: Rational, a: Int, b: Int) raises:
    var g = gcd(a, b)
    var sign = 1 if b > 0 else -1
    assert_equal(q.numerator(), Int64(sign * a // g))
    assert_equal(q.denominator(), Int64(sign * b // g))
    assert_equal(gcd(Int(q.numerator()), Int(q.denominator())), 1)
    assert_true(q.denominator() > 0)


def test_normalization_hash_and_format() raises:
    var seen = Set[Rational]()
    for a in range(-48, 49):
        for b in range(-32, 33):
            if b == 0:
                continue
            var q = Rational(Int64(a), Int64(b))
            _check(q, a, b)
            var other = Rational(Int64(-5 * a), Int64(-5 * b))
            assert_equal(q, other)
            assert_equal(hash(q), hash(other))
            seen.add(q)
            assert_true(other in seen)
    assert_equal(String(Rational(0, -7)), "0/1")
    assert_equal(String(Rational(14, -6)), "-7/3")
    assert_equal(String(Rational(5)), "5/1")
    with assert_raises(error=RationalError.zero_denominator):
        _ = Rational(0, 0)


def test_arithmetic_against_unreduced_products() raises:
    var state = UInt64(49217)
    for _ in range(12000):
        state = state * 6364136223846793005 + 1442695040888963407
        var a = Int(state & 2047) - 1023
        var b = Int((state >> 12) & 511) + 1
        var c = Int((state >> 24) & 2047) - 1023
        var d = Int((state >> 36) & 511) + 1
        var x = Rational(Int64(a), Int64(b))
        var y = Rational(Int64(c), Int64(d))
        _check(x + y, a * d + b * c, b * d)
        _check(x - y, a * d - b * c, b * d)
        _check(x * y, a * c, b * d)
        _check(-x, -a, b)
        assert_equal(x < y, a * d < c * b)
        assert_equal(x == y, a * d == c * b)
        assert_equal(x >= y, a * d >= c * b)
        if c:
            _check(x / y, a * d, b * c)
            _check(y.reciprocal(), d, c)


def test_full_range_and_cancellation_before_narrowing() raises:
    var m = Int64.min
    var p = Int64.max
    var one = Rational(1)
    assert_equal(Rational(m, m), one)
    assert_equal(Rational(0, m), Rational(0))
    assert_equal(Rational(2, m), Rational(-1, 4611686018427387904))
    assert_equal(Rational(m, -2), Rational(4611686018427387904))
    assert_equal(Rational(m) / Rational(m), one)
    assert_equal(Rational(m) - Rational(m), Rational(0))
    assert_equal(Rational(m) + Rational(p), Rational(-1))
    assert_equal(Rational(p, p - 1) * Rational(p - 1, p), one)
    assert_equal(Rational(p - 1, p) + Rational(1, p), one)
    var near = Rational(p - 1, p)
    assert_true(near > Rational(p - 2, p - 1))
    assert_true(Rational(m, p) < Rational(-1))
    var h = Int64(4611686018427387903)
    assert_equal(Rational(h + 2, h) + Rational(h - 2, h), Rational(2))
    assert_equal(Rational(p, 2) + Rational(p, 2), Rational(p))
    assert_equal(Rational(m, p) / Rational(m, p), one)
    assert_equal(Rational(0) / Rational(m), Rational(0))


def test_exact_errors_and_unchanged_inputs() raises:
    var minq = Rational(Int64.min)
    var maxq = Rational(Int64.max)
    with assert_raises(error=RationalError.overflow):
        _ = Rational(1, Int64.min)
    with assert_raises(error=RationalError.overflow):
        _ = Rational(Int64.min, -1)
    with assert_raises(error=RationalError.overflow):
        _ = -minq
    with assert_raises(error=RationalError.overflow):
        _ = minq.reciprocal()
    with assert_raises(error=RationalError.overflow):
        _ = maxq + Rational(1)
    with assert_raises(error=RationalError.overflow):
        _ = minq - Rational(1)
    with assert_raises(error=RationalError.overflow):
        _ = maxq * maxq
    with assert_raises(error=RationalError.overflow):
        _ = Rational(1, Int64.max) + Rational(1, 2)
    with assert_raises(error=RationalError.overflow):
        _ = minq / Rational(-1)
    with assert_raises(error=RationalError.division_by_zero):
        _ = Rational(0).reciprocal()
    with assert_raises(error=RationalError.division_by_zero):
        _ = minq / Rational(0)
    assert_equal(minq.numerator(), Int64.min)
    assert_equal(maxq.numerator(), Int64.max)


def _batches[dtype: DType]() raises:
    comptime Q = FixedRational[dtype]
    comptime T = Scalar[dtype]
    var a = List[Q]()
    var b = List[Q]()
    for i in range(89):
        a.append(Q(T(i * 17 % 123 - 61), T(i * 7 % 83 + 1)))
        b.append(Q(T(i * 29 % 97 - 48), T(i * 3 % 87 + 1)))
    a[1] = Q(T.min, T.max)
    b[1] = Q(-1)
    a[2] = Q(T.max - 1, T.max)
    b[2] = Q(T.max - 2, T.max - 1)
    b[4] = a[4]
    for n in [0, 1, 2, 3, 7, 8, 9, 15, 16, 17, 31, 32, 33, 87]:
        var x = a[1 : n + 1]
        var y = b[1 : n + 1]
        comptime for w in [1, 2, 4, 8, 16]:
            var v = compare_rationals[w](x, y)
            assert_equal(len(v), n)
            for i in range(n):
                comptime W = Scalar[.int128]
                var l = W(x[i].numerator()) * W(y[i].denominator())
                var r = W(y[i].numerator()) * W(x[i].denominator())
                assert_equal(v[i], Int8(Int(l > r) - Int(l < r)))
        assert_equal(len(compare_rationals(x, x)), n)
    with assert_raises(error=RationalError.length_mismatch):
        _ = compare_rationals[4](a[:12], a[:11])
    assert_equal(Q(T.min, T.min), Q(1))
    assert_equal(Q(T.max, 2) + Q(T.max, 2), Q(T.max))
    assert_equal(Q(T.min) / Q(T.min), Q(1))
    assert_equal(Q(T.max, T.max - 1) * Q(T.max - 1, T.max), Q(1))
    with assert_raises(error=RationalError.overflow):
        _ = Q(T.min) - Q(1)


def test_widths_signed_ranges_tails_and_unaligned_subspans() raises:
    comptime for t in [DType.int8, DType.int16, DType.int32, DType.int64]:
        _batches[t]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
