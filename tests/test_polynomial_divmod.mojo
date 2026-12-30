"""Quotient and remainder over exact coefficient fields."""

from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from std.collections import Span
from datastructures import (
    Polynomial,
    PolynomialField,
    PrimePolynomialField,
    polynomial_divmod,
)
from datastructures.polynomial import _DIVISION_TERMS
from polynomial_model import EagerField, terms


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


def check_products[modulus: UInt64](n: Int, m: Int, sparse: Bool) raises:
    # Long division over the same residues is the independent model.
    var seed = UInt64(n * 1009 + m)
    var a = terms(n, modulus, sparse, seed)
    var b = terms(m, modulus, sparse, seed)
    comptime F = PrimePolynomialField[modulus]
    comptime E = EagerField[modulus]
    var q, r = polynomial_divmod(Polynomial[E](Span(a)), Polynomial[E](Span(b)))
    var q0, r0 = polynomial_divmod(
        Polynomial[F](Span(a)), Polynomial[F](Span(b))
    )
    assert_equal(q._coefficients, q0._coefficients)
    assert_equal(r._coefficients, r0._coefficients)


def test_products_match_long_division() raises:
    for m in range(1, 20):
        for n in range(0, 64):
            for sparse in [False, True]:
                check_products[2](n, m, sparse)
                check_products[3](n, m, sparse)
                check_products[4294967291](n, m, sparse)
    with assert_raises():
        _ = polynomial_divmod(
            Polynomial[EagerField[2]](), Polynomial[EagerField[2]]()
        )


def check_reconstruction[modulus: UInt64](k: Int, m: Int) raises:
    # The product comes from Polynomial.multiply, whose tests are separate.
    comptime P = Polynomial[PrimePolynomialField[modulus]]
    var seed = UInt64(k + 3 * m)
    var q = P(Span(terms(k, modulus, k % 2 == 0, seed)))
    var b = P(Span(terms(m, modulus, False, seed)))
    var r = P(Span(terms(m - 1, modulus, m % 2 == 0, seed)))
    var a = q.multiply(b)
    var top, rest = polynomial_divmod(a.add(r), b)
    assert_equal(top._coefficients, q._coefficients)
    assert_equal(rest._coefficients, r._coefficients)
    var exact, zero = polynomial_divmod(a, b)
    assert_equal(exact._coefficients, q._coefficients)
    assert_equal(len(zero), 0)


def test_long_operands_across_cutoff() raises:
    comptime cut = _DIVISION_TERMS
    for k, m in [
        (cut - 1, cut),
        (cut, cut - 1),
        (cut, cut),
        (cut + 1, cut + 1),
        (3 * cut + 5, cut),
        (cut, 4 * cut + 1),
        (2 * cut + 77, 2 * cut + 78),
    ]:
        check_reconstruction[2](k, m)
        check_reconstruction[65537](k, m)
        check_reconstruction[4294967291](k, m)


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
