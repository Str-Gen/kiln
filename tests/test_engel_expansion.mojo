"""Exact Engel series, finite work limits and nondecreasing denominators."""

from std.math import inf, nan, nextafter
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
    EngelExpansion,
    ExpansionError as Failure,
)


def test_reciprocals_integers_and_terminators() raises:
    for n in range(1, 65):
        var f = EngelExpansion(BigRational(1, n), max_terms=1)
        assert_equal(len(f), 1)
        assert_true(f.is_exact())
        assert_equal(f.digits()[0], BigInt(n))
        assert_equal(f.prefix(), BigRational(1, n))
        var g = EngelExpansion(Float64(n), max_terms=n)
        assert_equal(len(g), n)
        assert_true(g.is_exact())
        for d in g.digits():
            assert_equal(d, BigInt(1))
    var x = EngelExpansion(BigRational(7, 12))
    assert_equal(len(x), 2)
    assert_equal(x.digits()[0], BigInt(2))
    assert_equal(x.digits()[1], BigInt(6))
    assert_equal(x.prefix(), BigRational(7, 12))
    var z = EngelExpansion(0.75)
    assert_equal(z.digits()[0], BigInt(2))
    assert_equal(z.digits()[1], BigInt(2))
    assert_equal(len(z), 2)


def test_recursive_bound_and_forward_sum() raises:
    for num in range(1, 40):
        for den in range(1, 36):
            var x = BigRational(num, den)
            var f = EngelExpansion(x, max_terms=num)
            assert_true(f.is_exact())
            var product = BigInt(1)
            var sum = BigRational()
            var rest = num
            var previous = 1
            for i in range(len(f)):
                var d = f.digits()[i].to_int()
                assert_true(d >= previous)
                assert_true((d - 1) * rest < den and d * rest >= den)
                var new_rest = d * rest - den
                assert_true(0 <= new_rest and new_rest < rest)
                rest = new_rest
                previous = d
                product = product * BigInt(d)
                sum = sum + BigRational(BigInt(1), product.copy())
                assert_equal(f.prefix(i + 1), sum)
            assert_equal(rest, 0)
            assert_equal(sum, x)
            assert_equal(f.prefix(), x)


def test_budget_and_independent_copy() raises:
    var x = BigRational(31, 32)
    var f = EngelExpansion(x)
    assert_equal(len(f), 5)
    for k in range(1, 6):
        var short = EngelExpansion(x, max_terms=k)
        assert_equal(len(short), k)
        assert_equal(short.is_exact(), k == 5)
        assert_equal(short.prefix(), BigRational((1 << k) - 1, 1 << k))
        assert_equal(short.prefix(), f.prefix(k))
    var twin = f.copy()
    f = EngelExpansion(0.125)
    assert_equal(twin.prefix(), x)
    assert_equal(f.prefix(), BigRational(1, 8))
    # An enormous cap is a maximum, never a request to reserve that space.
    assert_equal(len(EngelExpansion(0.5, max_terms=Int.max)), 1)
    var large = EngelExpansion(Float64.max_finite, max_terms=37)
    assert_equal(len(large), 37)
    assert_false(large.is_exact())
    assert_equal(large.prefix(), BigRational(37))


def test_subnormals_and_wide_digits() raises:
    var tiny = bitcast[.float64](UInt64(1))
    var f = EngelExpansion(tiny)
    assert_true(f.is_exact())
    assert_equal(len(f), 1)
    assert_equal(f.digits()[0], BigInt(1) << 1074)
    assert_equal(f.prefix(), BigRational.from_float64(tiny))
    var k = (BigInt(1) << 1200) + BigInt(3)
    var g = EngelExpansion(BigRational(BigInt(1), k.copy()))
    assert_equal(g.digits()[0], k)
    assert_true(g.is_exact())
    for y in [nextafter(Float64(1), 0), nextafter(Float64(0.5), 1), 0.625]:
        var z = EngelExpansion(y)
        assert_true(z.is_exact())
        assert_equal(z.prefix(), BigRational.from_float64(y))


def test_rejections() raises:
    var negative = BigRational(-7, 13)
    var zero = BigRational()
    for x in [Float64(0), -0.0, -0.5, -1]:
        with assert_raises(error=Failure.nonpositive):
            _ = EngelExpansion(x)
    with assert_raises(error=Failure.nonpositive):
        _ = EngelExpansion(negative)
    for x in [inf[.float64](), -inf[.float64](), nan[.float64]()]:
        with assert_raises(error=Failure.nonfinite_input):
            _ = EngelExpansion(x)
        with assert_raises(error=Failure.invalid_budget):
            _ = EngelExpansion(x, max_terms=0)
    with assert_raises(error=Failure.invalid_budget):
        _ = EngelExpansion(zero, max_terms=-1)
    var f = EngelExpansion(0.5)
    for k in [-1, 0, 2]:
        with assert_raises(error=Failure.invalid_prefix):
            _ = f.prefix(k)


def test_word_boundary_and_prefix_carry() raises:
    for bits in [31, 32, 63, 64, 65, 127]:
        var power = BigInt(1) << bits
        for offset in [-1, 0, 1]:
            var b = power + BigInt(offset)
            var tiny = BigRational(BigInt(1), b.copy())
            var z = EngelExpansion(tiny)
            assert_equal(z.digits()[0], b)
            assert_equal(z.prefix(), tiny)
        for whole in [0, 1, 3]:
            var x = BigRational(
                BigInt(whole + 1) * power - BigInt(1), power.copy()
            )
            var f = EngelExpansion(x)
            assert_equal(len(f), bits + whole)
            assert_equal(f.prefix(), x)
            for i in range(len(f)):
                assert_equal(f.digits()[i], BigInt(1 if i < whole else 2))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
