"""Quotient and remainder over exact coefficient fields."""

from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from std.collections import Span
from datastructures import (
    Polynomial,
    PolynomialField,
    PrimePolynomialField,
    polynomial_divmod,
)


def test_reconstruction() raises:
    comptime F = PrimePolynomialField[101]
    comptime P = Polynomial[F]
    for seed in range(128):
        var a = Array[UInt64, 7](fill=0)
        var b = Array[UInt64, 4](fill=0)
        for i in range(7):
            a[i] = UInt64((seed * 17 + i * 3) % 101)
        for j in range(4):
            b[j] = UInt64((seed * 5 + j * 7) % 101)
        b[3] = UInt64(seed % 100 + 1)
        var p = P(Span(a))
        var q = P(Span(b))
        var division = polynomial_divmod(p, q)
        var reconstructed = division[0].multiply(q).add(division[1])
        assert_equal(reconstructed.degree(), p.degree())
        for i in range(len(p)):
            assert_equal(reconstructed.coefficient(i), p.coefficient(i))
        assert_true(division[1].degree() < q.degree())


def test_known_and_zero() raises:
    comptime P = Polynomial[PrimePolynomialField[7]]
    var a: Array[UInt64, 3] = [1, 2, 1]
    var b: Array[UInt64, 2] = [1, 1]
    var u = P(Span(a))
    var v = P(Span(b))
    var division = polynomial_divmod(u, v)
    assert_equal(division[0].degree(), 1)
    assert_equal(division[0].coefficient(0), UInt64(1))
    assert_equal(division[0].coefficient(1), UInt64(1))
    assert_equal(division[1].degree(), -1)
    var reversed = polynomial_divmod(v, u)
    assert_equal(reversed[0].degree(), -1)
    assert_equal(reversed[1].coefficient(0), UInt64(1))
    var zero = polynomial_divmod(P(), v)
    assert_equal(zero[0].degree(), -1)
    assert_equal(zero[1].degree(), -1)
    with assert_raises():
        _ = polynomial_divmod(u, P())


def test_large_prime_and_binary() raises:
    comptime F = PrimePolynomialField[4294967291]
    assert_equal(F.multiply(4294967290, 4294967290), UInt64(1))
    assert_equal(F.divide(1, 4294967290), UInt64(4294967290))
    assert_equal(PrimePolynomialField[2].divide(1, 1), UInt64(1))
    with assert_raises():
        _ = F.divide(1, 0)


struct _Five[broken: Bool = False](PolynomialField):
    """Client-supplied policy with signed storage and trial division."""

    comptime Value = Int

    @staticmethod
    def zero() -> Int:
        return 0

    @staticmethod
    def one() -> Int:
        return 1

    @staticmethod
    def is_zero(value: Int) -> Bool:
        return value == 0

    @staticmethod
    def normalize(value: Int) raises -> Int:
        return value % 5

    @staticmethod
    def add(a: Int, b: Int) raises -> Int:
        return (a + b) % 5

    @staticmethod
    def subtract(a: Int, b: Int) raises -> Int:
        return (a + 5 - b) % 5

    @staticmethod
    def multiply(a: Int, b: Int) raises -> Int:
        return a * b % 5

    @staticmethod
    def divide(a: Int, b: Int) raises -> Int:
        comptime if Self.broken:
            return 0
        if b != 0:
            for c in range(5):
                if c * b % 5 == a:
                    return c
        raise Error("undefined field division")


def test_custom_field_and_constant_divisor() raises:
    comptime P = Polynomial[_Five[False]]
    var a: Array[Int, 4] = [-1, 0, 7, 5]
    var b: Array[Int, 1] = [3]
    var q, r = polynomial_divmod(P(Span(a)), P(Span(b)))
    assert_equal(q.degree(), 2)
    assert_equal(q.coefficient(0), 3)
    assert_equal(q.coefficient(1), 0)
    assert_equal(q.coefficient(2), 4)
    assert_equal(len(r), 0)


def test_all_small_ternary_divisions() raises:
    # Every cubic or shorter over {0,1,2}, every nonzero quadratic or shorter.
    comptime P = Polynomial[PrimePolynomialField[3]]
    for i in range(81):
        var a = Array[UInt64, 4](fill=0)
        var code = i
        for k in range(4):
            a[k] = UInt64(code % 3)
            code //= 3
        var f = P(Span(a))
        for j in range(1, 27):
            var b: Array[UInt64, 3] = [
                UInt64(j % 3),
                UInt64((j // 3) % 3),
                UInt64(j // 9),
            ]
            var g = P(Span(b))
            var q, r = polynomial_divmod(f, g)
            assert_true(r.degree() < g.degree())
            assert_equal(q.degree(), max(-1, f.degree() - g.degree()))
            # Reconstruct each coefficient independently of Polynomial math.
            for k in range(4):
                var v = r.coefficient(k)
                for l in range(min(k + 1, 3)):
                    v += b[l] * q.coefficient(k - l)
                assert_equal(v % 3, a[k])
                assert_equal(f.coefficient(k), a[k])
                if k < 3:
                    assert_equal(g.coefficient(k), b[k])


def test_broken_field_is_rejected_on_failed_cancellation() raises:
    comptime P = Polynomial[_Five[True]]
    var a: Array[Int, 2] = [2, 1]
    var p = P(Span(a))
    with assert_raises():
        _ = polynomial_divmod(p, p)
    assert_equal(p.degree(), 1)
    assert_equal(p.coefficient(1), 1)


def test_largest_prime_normalization() raises:
    comptime F = PrimePolynomialField[4294967291]
    var raw: Array[UInt64, 3] = [UInt64.max, 4294967290, 4294967291]
    var p = Polynomial[F](Span(raw))
    assert_equal(p.degree(), 1)
    assert_equal(p.coefficient(0), UInt64(24))
    assert_equal(F.add(4294967290, 4294967290), UInt64(4294967289))
    assert_equal(F.subtract(0, 4294967290), UInt64(1))
    var q, r = polynomial_divmod(p, p)
    assert_equal(q.degree(), 0)
    assert_equal(q.coefficient(0), UInt64(1))
    assert_equal(r.degree(), -1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
