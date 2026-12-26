"""Monic polynomial GCD, including independent divisor enumeration."""

from std.testing import TestSuite, assert_equal, assert_true
from std.collections import Span
from datastructures import (
    Polynomial,
    PrimePolynomialField,
    polynomial_divmod,
    polynomial_gcd,
)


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
