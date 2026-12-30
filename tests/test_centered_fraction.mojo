"""Nearest-integer expansions with signed quotients and bounded prefixes."""

from std.math import inf, nan, nextafter, round
from std.memory import bitcast
from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import (
    BigInt,
    BigRational,
    CenteredContinuedFraction as Fraction,
    CenteredFractionError as Failure,
)


def test_halves_and_neighbors() raises:
    for n in range(-32, 33):
        var x = Float64(n) + 0.5
        var f = Fraction(x)
        var a = n + 1 if x > 0 else n
        assert_equal(len(f), 2)
        assert_equal(f.coefficients()[0], BigInt(a))
        assert_equal(f.coefficients()[1], BigInt(-2 if x > 0 else 2))
        assert_equal(f.convergent(1), BigRational(a))
        assert_equal(f.convergent(), BigRational(2 * n + 1, 2))
        assert_true(f.is_exact())
        for neighbor in [
            nextafter(x, Float64(n)),
            nextafter(x, Float64(n + 1)),
        ]:
            var g = Fraction(neighbor)
            assert_equal(g.coefficients()[0], BigInt(Int(round(neighbor))))
    var example = Fraction(BigRational(7, 4))
    assert_equal(example.coefficients()[0], BigInt(2))
    assert_equal(example.coefficients()[1], BigInt(-4))


def test_small_rationals_and_prefixes() raises:
    for num in range(-47, 48):
        for den in range(1, 34):
            var target = BigRational(num, den)
            var f = Fraction(target)
            assert_true(f.is_exact())
            var p0 = 0
            var p1 = 1
            var q0 = 1
            var q1 = 0
            var a = num
            var b = den
            for i in range(len(f)):
                # Evaluate the signed small rational in the machine domain.
                var expected = (2 * abs(a) + abs(b)) // (2 * abs(b))
                if (a < 0) != (b < 0):
                    expected = -expected
                var c = f.coefficients()[i].to_int()
                assert_equal(c, expected)
                if i:
                    assert_true(abs(c) >= 2)
                var rest = a - b * c
                assert_true(2 * abs(rest) <= abs(b))
                a = b
                b = rest
                var p = c * p1 + p0
                var q = c * q1 + q0
                assert_equal(abs(p * q1 - q * p1), 1)
                assert_equal(f.convergent(i + 1), BigRational(p, q))
                p0 = p1
                p1 = p
                q0 = q1
                q1 = q
            assert_equal(b, 0)
            assert_equal(f.convergent(), target)


def test_finite_encodings() raises:
    var state = UInt64(20261230)
    for i in range(2047):
        state = state * 6364136223846793005 + 1442695040888963407
        var x = bitcast[.float64](
            (state & 0x800FFFFFFFFFFFFF) | (UInt64(i) << 52)
        )
        var f = Fraction(x)
        assert_true(f.is_exact())
        assert_true(1 <= len(f) and len(f) <= 1075)
        assert_equal(f.convergent(), BigRational.from_float64(x))
    var tiny = bitcast[.float64](UInt64(1))
    var min_fraction = Fraction(-tiny)
    assert_equal(len(min_fraction), 2)
    assert_equal(min_fraction.coefficients()[1], -(BigInt(1) << 1074))
    var max_fraction = Fraction(Float64.max_finite)
    assert_equal(len(max_fraction), 1)
    assert_equal(max_fraction.coefficients()[0].bit_length(), 1024)
    for zero in [Float64(0), -0.0]:
        var z = Fraction(zero)
        assert_true(z.is_exact())
        assert_equal(len(z), 1)
        assert_equal(z.convergent(), BigRational(0))


def test_budget_and_independent_copies() raises:
    var target = Float64(3.141592653589793)
    var all_terms = Fraction(target, max_terms=Int.max)
    assert_true(all_terms.is_exact())
    assert_equal(all_terms.convergent(2), BigRational(22, 7))
    for k in range(1, len(all_terms) + 1):
        var prefix = Fraction(target, max_terms=k)
        assert_equal(len(prefix), k)
        assert_equal(prefix.is_exact(), k == len(all_terms))
        assert_equal(prefix.convergent(), all_terms.convergent(k))
        for i in range(k):
            assert_equal(prefix.coefficients()[i], all_terms.coefficients()[i])
    var saved = all_terms.copy()
    all_terms = Fraction(Float64(1))
    assert_equal(all_terms.convergent(), BigRational(1))
    assert_equal(saved.convergent().to_float64(), target)
    var short = Fraction(BigRational(7, 4), max_terms=1)
    assert_false(short.is_exact())
    assert_equal(short.convergent(), BigRational(2))


def test_rational_beyond_binary64_term_bound() raises:
    # Every partial quotient is 3. Each nonfinal remainder is less
    # than 1/2, so the centered algorithm follows this exact prefix.
    var p = BigInt(1)
    var q = BigInt()
    for _ in range(1088):
        var next = BigInt(3) * p + q
        q = p^
        p = next^
    var x = BigRational(p^, q^)
    var short = Fraction(x)
    assert_false(short.is_exact())
    assert_equal(len(short), 1075)
    var complete = Fraction(x, max_terms=1088)
    assert_equal(len(complete), 1088)
    assert_true(complete.is_exact())
    assert_equal(complete.convergent(), x)
    assert_equal(short.convergent(), complete.convergent(1075))
    for term in complete.coefficients():
        assert_equal(term, BigInt(3))


def test_invalid_arguments() raises:
    var one = BigRational(1)
    for n in [Int.min, -1, 0]:
        with assert_raises(error=Failure.invalid_budget):
            _ = Fraction(nan[.float64](), max_terms=n)
        with assert_raises(error=Failure.invalid_budget):
            _ = Fraction(one, max_terms=n)
    for x in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises(error=Failure.nonfinite_input):
            _ = Fraction(x)
    var f = Fraction(Float64(0.5))
    for i in [-1, 0, 3, Int.max]:
        with assert_raises(error=Failure.invalid_prefix):
            _ = f.convergent(i)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
