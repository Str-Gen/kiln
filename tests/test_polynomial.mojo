"""Coefficient ownership, arithmetic policies, direct convolution and Horner."""

from std.testing import TestSuite, assert_equal, assert_raises
from std.collections import Span
from std.math import inf, nan
from std.math.polynomial import polynomial_evaluate
from datastructures import (
    Polynomial,
    PolynomialRing,
    CheckedIntPolynomialRing,
    FloatPolynomialRing,
    PrimePolynomialField,
)


struct ModSeven(PolynomialRing):
    comptime Value = UInt64

    @staticmethod
    def zero() -> UInt64:
        return 0

    @staticmethod
    def is_zero(value: UInt64) -> Bool:
        return value == 0

    @staticmethod
    def normalize(value: UInt64) raises -> UInt64:
        return value % 7

    @staticmethod
    def add(a: UInt64, b: UInt64) raises -> UInt64:
        return (a + b) % 7

    @staticmethod
    def subtract(a: UInt64, b: UInt64) raises -> UInt64:
        return (a + 7 - b) % 7

    @staticmethod
    def multiply(a: UInt64, b: UInt64) raises -> UInt64:
        return a * b % 7


def test_normalization_and_copy() raises:
    comptime P = Polynomial[CheckedIntPolynomialRing]
    var coefficients: Array[Int64, 4] = [1, -2, 3, 0]
    var a = P(Span(coefficients))
    coefficients[0] = 0
    assert_equal(a.degree(), 2)
    assert_equal(a.coefficient(0), Int64(1))
    assert_equal(a.coefficient(99), Int64(0))
    var b = a.copy()
    var zero = a.subtract(b)
    assert_equal(zero.degree(), -1)
    assert_equal(zero.evaluate(9), Int64(0))
    assert_equal(a.multiply(zero).degree(), -1)
    with assert_raises():
        _ = a.coefficient(-1)


def test_convolution_model() raises:
    comptime P = Polynomial[CheckedIntPolynomialRing]
    for seed in range(64):
        var a = Array[Int64, 7](fill=0)
        var b = Array[Int64, 5](fill=0)
        for i in range(7):
            a[i] = Int64((seed * 17 + i * 3) % 11 - 5)
        for j in range(5):
            b[j] = Int64((seed * 5 + j * 7) % 13 - 6)
        var p = P(Span(a))
        var q = P(Span(b))
        var c = p.multiply(q)
        for k in range(11):
            var expected = Int64(0)
            for i in range(7):
                if 0 <= k - i < 5:
                    expected += a[i] * b[k - i]
            assert_equal(c.coefficient(k), expected)
        var sum = p.add(q)
        var difference = p.subtract(q)
        for i in range(7):
            var rhs = b[i] if i < 5 else Int64(0)
            assert_equal(sum.coefficient(i), a[i] + rhs)
            assert_equal(difference.coefficient(i), a[i] - rhs)
        assert_equal(c.evaluate(2), p.evaluate(2) * q.evaluate(2))


def test_policies_and_failures() raises:
    var x: Array[UInt64, 3] = [1, 8, 7]
    var p = Polynomial[ModSeven](Span(x))
    assert_equal(p.degree(), 1)
    assert_equal(p.multiply(p).coefficient(1), UInt64(2))
    var a: Array[Int64, 1] = [Int64.max]
    var b = Polynomial[CheckedIntPolynomialRing](Span(a))
    with assert_raises():
        _ = b.add(b)
    with assert_raises():
        _ = b.multiply(b)
    var f: Array[Float64, 2] = [1.5, 2.5]
    var q = Polynomial[FloatPolynomialRing](Span(f))
    assert_equal(q.evaluate(2), 6.5)
    f[0] = nan[.float64]()
    with assert_raises():
        _ = Polynomial[FloatPolynomialRing](Span(f))


def test_empty_constant_and_nonfinite() raises:
    comptime P = Polynomial[FloatPolynomialRing]
    var empty = Array[Float64, 0](fill=0)
    var z = P(Span(empty))
    assert_equal(len(z), 0)
    assert_equal(z.degree(), -1)
    assert_equal(z.coefficient(Int.max), 0.0)
    with assert_raises():
        _ = z.evaluate(nan[.float64]())
    var a: Array[Float64, 3] = [-0.0, -0.0, -0.0]
    assert_equal(P(Span(a)).degree(), -1)
    a[0] = 1e308
    var c = P(Span(a))
    assert_equal(c.evaluate(1e308), 1e308)
    assert_equal(z.subtract(c).coefficient(0), -1e308)
    with assert_raises():
        _ = c.add(c)
    with assert_raises():
        _ = c.multiply(c)
    a[2] = inf[.float64]()
    with assert_raises():
        _ = P(Span(a))


def test_checked_intermediate_limits() raises:
    comptime R = CheckedIntPolynomialRing
    comptime P = Polynomial[R]
    var values: Array[Int64, 2] = [Int64.min, Int64.max]
    var p = P(Span(values))
    assert_equal(p.evaluate(1), Int64(-1))
    with assert_raises():
        _ = p.evaluate(2)
    with assert_raises():
        _ = P().subtract(p)
    with assert_raises():
        _ = R.subtract(Int64.min, 1)
    with assert_raises():
        _ = R.multiply(Int64.min, -1)
    assert_equal(R.multiply(Int64.min, 1), Int64.min)
    assert_equal(R.add(Int64.max, Int64.min), Int64(-1))
    assert_equal(p.subtract(p).degree(), -1)
    assert_equal(p.coefficient(0), Int64.min)


def test_stdlib_horner() raises:
    comptime coeffs = Array[Float64, 7](
        fill_with=lambda (i: Int): Float64(i - 3) / 8
    )
    var runtime = materialize[coeffs]()
    var p = Polynomial[FloatPolynomialRing](Span(runtime))
    for k in range(-32, 33):
        var x = Float64(k) / 16
        # The dyadic evaluation here is exact even with separate operations.
        assert_equal(p.evaluate(x), polynomial_evaluate[Span(coeffs)](x))


struct _Boxed(PolynomialRing):
    """Client policy with heap-owned coefficients to exercise copy semantics."""

    comptime Value = List[Int]

    @staticmethod
    def zero() -> Self.Value:
        return [0]

    @staticmethod
    def is_zero(value: Self.Value) -> Bool:
        return value[0] == 0

    @staticmethod
    def normalize(value: Self.Value) raises -> Self.Value:
        if len(value) != 1:
            raise Error("expected a boxed coefficient")
        return value.copy()

    @staticmethod
    def add(a: Self.Value, b: Self.Value) raises -> Self.Value:
        return [a[0] + b[0]]

    @staticmethod
    def subtract(a: Self.Value, b: Self.Value) raises -> Self.Value:
        return [a[0] - b[0]]

    @staticmethod
    def multiply(a: Self.Value, b: Self.Value) raises -> Self.Value:
        return [a[0] * b[0]]


def test_owned_coefficients() raises:
    comptime P = Polynomial[_Boxed]
    var a: Array[List[Int], 3] = [[2], [3], [0]]
    var p = P(Span(a))
    a[0][0] = 100
    var retrieved = p.coefficient(0)
    retrieved[0] = 100
    var q = p.copy().multiply(p)
    assert_equal(q.coefficient(0)[0], 4)
    assert_equal(q.coefficient(1)[0], 12)
    assert_equal(q.coefficient(2)[0], 9)
    assert_equal(q.add(p).coefficient(2)[0], 9)
    assert_equal(p.subtract(q).coefficient(2)[0], -9)
    assert_equal(q.evaluate([2])[0], 64)
    a[1].append(99)
    with assert_raises():
        _ = P(Span(a))
    assert_equal(p.evaluate([2])[0], 8)


def _check_field[p: UInt64](n: Int, m: Int, mut seed: UInt64) raises:
    comptime P = Polynomial[PrimePolynomialField[p]]
    var a = List[UInt64](capacity=n)
    var b = List[UInt64](capacity=m)
    for i in range(n + m):
        seed = seed * 6364136223846793005 + 1442695040888963407
        # A quarter of the values are the largest residue.
        var value = p - 1 if (seed >> 62) == 0 else (seed >> 20) % p
        if i < n:
            a.append(value)
        else:
            b.append(value)
    # The leading coefficients are units, so no product term is trimmed.
    a[n - 1] = p - 1
    b[m - 1] = 1
    var product = P(Span(a)).multiply(P(Span(b)))
    assert_equal(len(product), n + m - 1)
    # Column sums in 128 bits, reduced once.
    for k in range(n + m - 1):
        var total = UInt128(0)
        for i in range(max(0, k - m + 1), min(n, k + 1)):
            total += UInt128(a[i]) * UInt128(b[k - i])
        assert_equal(product.coefficient(k), UInt64(total % UInt128(p)))


def test_prime_field_transforms() raises:
    var seed = UInt64(66)
    for n, m in [
        (95, 95),
        (96, 95),
        (96, 96),
        (97, 200),
        (384, 96),
        (96, 385),
        (255, 300),
        (256, 256),
        (257, 256),
        (1100, 257),
        (600, 700),
    ]:
        _check_field[2](n, m, seed)
        _check_field[65537](n, m, seed)
        _check_field[998244353](n, m, seed)
        _check_field[4294967291](n, m, seed)


def test_checked_transforms_keep_overflow_rules() raises:
    comptime P = Polynomial[CheckedIntPolynomialRing]
    # Up to 500 terms of magnitude 2^54 stay below 2^63.
    for n in [95, 96, 127, 128, 500]:
        for sign in [Int64(1), -1]:
            var size = Int64(1) << 27
            var a = P(Span(List[Int64](length=n, fill=size)))
            var b = P(Span(List[Int64](length=n + 3, fill=sign * size)))
            var product = a.multiply(b)
            for k in range(2 * n + 2):
                var terms = min(k + 1, min(n, 2 * n + 2 - k))
                assert_equal(
                    product.coefficient(k), sign * size * size * Int64(terms)
                )
    # 128 terms of magnitude 2^56 reach 2^63 exactly in the middle column.
    for sign in [Int64(1), -1]:
        var a = P(Span(List[Int64](length=128, fill=Int64(1) << 28)))
        var b = P(Span(List[Int64](length=128, fill=sign * (Int64(1) << 28))))
        if sign > 0:
            with assert_raises():
                _ = a.multiply(b)
        else:
            assert_equal(a.multiply(b).coefficient(127), Int64.min)
    # Large values in few places cannot overflow, but fail the size bound.
    var sparse = List[Int64](length=200, fill=0)
    sparse[0] = Int64.max
    sparse[199] = Int64.min
    var ones = List[Int64](length=150, fill=0)
    ones[149] = 1
    var shifted = P(Span(sparse)).multiply(P(Span(ones)))
    assert_equal(shifted.coefficient(149), Int64.max)
    assert_equal(shifted.coefficient(348), Int64.min)
    # A later cancellation still cannot rescue an overflowing sum.
    var up = List[Int64](length=200, fill=1)
    var down = List[Int64](length=200, fill=Int64(1) << 62)
    for i in range(100):
        down[i] = -(Int64(1) << 62)
    with assert_raises():
        _ = P(Span(up)).multiply(P(Span(down)))


def test_signed_convolution_across_cutoff() raises:
    comptime P = Polynomial[CheckedIntPolynomialRing]
    var seed = UInt64(67)
    for n, m in [(95, 130), (96, 130), (130, 96), (700, 101)]:
        var a = List[Int64]()
        var b = List[Int64]()
        for i in range(n + m):
            seed = seed * 6364136223846793005 + 1442695040888963407
            var value = Int64(seed) >> 36
            if i < n:
                a.append(value)
            else:
                b.append(value)
        var product = P(Span(a)).multiply(P(Span(b)))
        for k in range(n + m - 1):
            var total = Int64(0)
            for i in range(max(0, k - m + 1), min(n, k + 1)):
                total += a[i] * b[k - i]
            assert_equal(product.coefficient(k), total)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
