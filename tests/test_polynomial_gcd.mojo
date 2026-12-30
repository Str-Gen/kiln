"""Monic polynomial GCD, including independent divisor enumeration."""

from std.testing import TestSuite, assert_equal, assert_true
from std.collections import Span
from datastructures import (
    Polynomial,
    PrimePolynomialField,
    polynomial_divmod,
    polynomial_gcd,
)
from datastructures.polynomial import _HALF_GCD_TERMS, _half_gcd
from polynomial_model import EagerField, terms


def test_known_factors() raises:
    comptime P = Polynomial[PrimePolynomialField[101]]
    for seed in range(32):
        var factor: Array[UInt64, 3] = [
            UInt64(seed + 1),
            UInt64(seed * 2 + 1),
            1,
        ]
        var a: Array[UInt64, 2] = [1, 1]
        var b: Array[UInt64, 2] = [2, 1]
        var f = P(Span(factor))
        var p = f.multiply(P(Span(a)))
        var q = f.multiply(P(Span(b)))
        var gcd = polynomial_gcd(p, q)
        assert_equal(gcd.degree(), 2)
        for k in range(3):
            assert_equal(gcd.coefficient(k), factor[k])
        assert_equal(polynomial_divmod(p, gcd)[1].degree(), -1)
        assert_equal(polynomial_divmod(q, gcd)[1].degree(), -1)


def test_zero_and_units() raises:
    comptime P = Polynomial[PrimePolynomialField[7]]
    assert_equal(polynomial_gcd(P(), P()).degree(), -1)
    var a: Array[UInt64, 2] = [2, 2]
    var b: Array[UInt64, 2] = [3, 1]
    var p = P(Span(a))
    var q = P(Span(b))
    var gcd = polynomial_gcd(P(), p)
    assert_equal(gcd.degree(), 1)
    assert_equal(gcd.coefficient(0), UInt64(1))
    assert_equal(gcd.coefficient(1), UInt64(1))
    gcd = polynomial_gcd(p, q)
    assert_equal(gcd.degree(), 0)
    assert_equal(gcd.coefficient(0), UInt64(1))


def check_halves[modulus: UInt64](a: List[UInt64], b: List[UInt64]) raises:
    # Euclid's algorithm over the same residues is the independent model.
    comptime F = Polynomial[PrimePolynomialField[modulus]]
    comptime E = Polynomial[EagerField[modulus]]
    var expected = polynomial_gcd(F(Span(a)), F(Span(b)))
    for swapped in [False, True]:
        var x = E(Span(b if swapped else a))
        var y = E(Span(a if swapped else b))
        var g = polynomial_gcd(x, y)
        assert_equal(g._coefficients, expected._coefficients)


def times[
    modulus: UInt64
](a: List[UInt64], b: List[UInt64]) raises -> List[UInt64]:
    comptime F = Polynomial[PrimePolynomialField[modulus]]
    return F(Span(a)).multiply(F(Span(b)))._coefficients.copy()


def check_pairs[modulus: UInt64]() raises:
    var seed = modulus
    for m in range(0, 34):
        for n in [0, 1, 2, m, m + 1, m + 2, 2 * m, 3 * m + 1]:
            for sparse in [False, True]:
                var a = terms(m, modulus, sparse, seed)
                var b = terms(n, modulus, not sparse, seed)
                var g = terms(1 + m // 2, modulus, sparse, seed)
                check_halves[modulus](a, b)
                # Equal operands, a multiple, and a common factor.
                check_halves[modulus](a, a)
                check_halves[modulus](a, times[modulus](a, b))
                check_halves[modulus](
                    times[modulus](a, g), times[modulus](b, g)
                )


def test_halves_match_euclid() raises:
    check_pairs[2]()
    check_pairs[3]()
    check_pairs[65537]()
    check_pairs[4294967291]()


def test_halves_by_quotient_degrees() raises:
    # Linear quotients give the longest remainder sequence. Longer ones
    # drop several degrees at once on both sides of the splits.
    comptime p = 101
    comptime P = Polynomial[PrimePolynomialField[p]]
    var seed = UInt64(5)
    for rounds in [10, 30, 70]:
        for drop in [2, 3, 9, rounds]:
            for place in range(rounds // 5 + 1):
                var x = P(Span(terms(3, p, False, seed)))
                var y = P()
                for i in range(rounds):
                    var size = drop if i % (rounds // 5 + 1) == place else 2
                    var q = P(Span(terms(size, p, False, seed)))
                    var next = q.multiply(x).add(y)
                    y = x^
                    x = next^
                check_halves[p](x._coefficients, y._coefficients)


def check_reduction[modulus: UInt64](n: Int, m: Int, sparse: Bool) raises:
    # The matrix has determinant 1 or -1, gives the reduced pair, and that
    # pair is the one of Euclid's algorithm at half the degree.
    comptime P = Polynomial[EagerField[modulus]]
    var seed = UInt64(n * 100 + m)
    var a = P(Span(terms(n, modulus, sparse, seed)))
    var b = P(Span(terms(m, modulus, False, seed)))
    var x = a.copy()
    var y = b.copy()
    var r = _half_gcd(x, y)
    var u = r.a.multiply(a).add(r.b.multiply(b))
    var v = r.c.multiply(a).add(r.d.multiply(b))
    assert_equal(u._coefficients, x._coefficients)
    assert_equal(v._coefficients, y._coefficients)
    var unit = r.a.multiply(r.d).subtract(r.b.multiply(r.c))
    assert_equal(unit.degree(), 0)
    assert_true(unit.coefficient(0) in (UInt64(1), modulus - 1))
    var half = n // 2
    while len(b) > half:
        var rest = polynomial_divmod(a, b)[1].copy()
        a = b^
        b = rest^
    assert_equal(a._coefficients, x._coefficients)
    assert_equal(b._coefficients, y._coefficients)


def test_half_reduction() raises:
    for n in range(1, 50):
        for m in [0, 1, n // 2, n // 2 + 1, n - 2, n - 1]:
            if 0 <= m < n:
                for sparse in [False, True]:
                    check_reduction[2](n, m, sparse)
                    check_reduction[7](n, m, sparse)
                    check_reduction[4294967291](n, m, sparse)


def check_common_factor[modulus: UInt64](n: Int, m: Int) raises:
    # The cofactors u and u v + 1 are coprime, so f is the exact answer.
    comptime P = Polynomial[PrimePolynomialField[modulus]]
    var seed = UInt64(n + m)
    var half = terms(m // 2, modulus, False, seed)
    half[len(half) - 1] = 1
    var f = P(Span(half))
    var u = P(Span(terms(m - m // 2 + 1, modulus, False, seed)))
    var v = P(Span(terms(n - m + 1, modulus, False, seed)))
    var one: Array[UInt64, 1] = [1]
    var a = u.multiply(f)
    var b = u.multiply(v).add(P(Span(one))).multiply(f)
    assert_equal(len(a), m)
    assert_equal(polynomial_gcd(a, b)._coefficients, f._coefficients)
    assert_equal(polynomial_gcd(b, a)._coefficients, f._coefficients)


def test_long_operands_across_cutoff() raises:
    comptime cut = _HALF_GCD_TERMS
    for n, m in [
        (cut - 1, cut - 1),
        (cut, cut),
        (cut + 1, cut),
        (2 * cut + 3, 2 * cut + 1),
        (4 * cut, cut + 5),
    ]:
        check_common_factor[2](n, m)
        check_common_factor[4294967291](n, m)


def _digits(code: Int) -> Array[UInt64, 3]:
    return [UInt64(code % 3), UInt64((code // 3) % 3), UInt64(code // 9)]


def test_all_quadratics_by_monic_divisor_sets() raises:
    # Encode coefficients as ternary digits, low degree first. Enumerate
    # every product of a monic polynomial and a sufficiently short cofactor.
    var divisors = Array[UInt32, 27](fill=0)
    for begin in [1, 3, 9]:
        for g in range(begin, 2 * begin):
            var a = _digits(g)
            for h in range(27 // begin):
                var b = _digits(h)
                var c0 = a[0] * b[0]
                var c1 = a[0] * b[1] + a[1] * b[0]
                var c2 = a[0] * b[2] + a[1] * b[1] + a[2] * b[0]
                var code = Int(c0 % 3 + 3 * (c1 % 3) + 9 * (c2 % 3))
                divisors[code] |= UInt32(1) << UInt32(g)
    comptime P = Polynomial[PrimePolynomialField[3]]
    for i in range(27):
        var a = _digits(i)
        var p = P(Span(a))
        for j in range(27):
            var b = _digits(j)
            var q = P(Span(b))
            var both = divisors[i] & divisors[j]
            # The unique common monic divisor of highest degree has the
            # largest encoding. Treat gcd(0,0) separately.
            var expected = 0
            if i != 0 or j != 0:
                for k in range(1, 18):
                    if both & (UInt32(1) << UInt32(k)):
                        expected = k
            var g = polynomial_gcd(p, q)
            var digits = _digits(expected)
            assert_true(g.degree() <= 2)
            for k in range(3):
                assert_equal(g.coefficient(k), digits[k])
            if expected != 0:
                assert_equal(g.coefficient(g.degree()), UInt64(1))
            else:
                assert_equal(g.degree(), -1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
