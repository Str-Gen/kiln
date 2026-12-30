"""Endpoint convention, signed integer parts and exact Lüroth cylinders."""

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
    LurothExpansion,
    ExpansionError as Failure,
)


def test_integers_and_reciprocals() raises:
    for m in range(-7, 8):
        var integer = LurothExpansion(Float64(m))
        assert_true(integer.is_exact())
        assert_equal(len(integer), 1)
        assert_equal(integer.digits()[0], BigInt(m))
        var a, b = integer.cylinder(1)
        assert_equal(a, BigRational(m))
        assert_equal(b, BigRational(m + 1))
        for k in range(2, 48):
            var x = BigRational(m * k + 1, k)
            var f = LurothExpansion(x, max_terms=2)
            assert_equal(len(f), 2)
            assert_true(f.is_exact())
            assert_equal(f.digits()[0], BigInt(m))
            assert_equal(f.digits()[1], BigInt(k - 1))
            var lo, hi = f.cylinder(2)
            assert_equal(lo, x)
            assert_equal(hi, BigRational(m * (k - 1) + 1, k - 1))
            assert_equal(f.prefix(), x)


def test_periodic_rational_and_prefixes() raises:
    var x = BigRational(2, 5)
    var f = LurothExpansion(x, max_terms=64)
    assert_equal(len(f), 64)
    assert_false(f.is_exact())
    assert_equal(f.digits()[0], BigInt())
    var power = BigInt(1)
    for j in range(1, len(f)):
        assert_equal(f.digits()[j], BigInt(2))
        power = power * BigInt(6)
        var a, b = f.cylinder(j + 1)
        assert_equal(a, f.prefix(j + 1))
        assert_true(a < x and x < b)
        assert_equal(b - a, BigRational(BigInt(1), power.copy()))
    var g = f.copy()
    f = LurothExpansion(0.5)
    assert_equal(g.prefix(), g.prefix(64))
    assert_true(f.is_exact())
    assert_false(g.is_exact())


def test_independent_forward_model() raises:
    for num in range(-15, 16):
        for den in range(1, 21):
            var x = BigRational(num, den)
            var f = LurothExpansion(x, max_terms=11)
            var m = num // den
            var a = num - m * den
            assert_true(0 <= a and a < den)
            assert_equal(f.digits()[0], BigInt(m))
            var sum = BigRational(m)
            var unit = BigRational(1)
            for i in range(1, len(f)):
                assert_true(a > 0)
                var d = (den - 1) // a
                assert_equal(f.digits()[i], BigInt(d))
                a = d * ((d + 1) * a - den)
                assert_true(0 <= a and a < den)
                sum = sum + unit * BigRational(1, d + 1)
                unit = unit * BigRational(1, d * (d + 1))
                var lo, hi = f.cylinder(i + 1)
                assert_equal(lo, sum)
                assert_equal(hi, sum + unit)
                assert_true(lo <= x and x < hi)
                assert_equal(lo + unit * BigRational(a, den), x)
            assert_equal(f.is_exact(), a == 0)
            assert_equal(f.prefix(), sum)


def test_floating_boundaries() raises:
    var below = LurothExpansion(nextafter(Float64(0.5), 0))
    var above = LurothExpansion(nextafter(Float64(0.5), 1))
    assert_equal(below.digits()[1], BigInt(2))
    assert_equal(above.digits()[1], BigInt(1))
    var tiny = bitcast[.float64](UInt64(1))
    var f = LurothExpansion(tiny)
    assert_equal(len(f), 2)
    assert_equal(f.digits()[1], (BigInt(1) << 1074) - BigInt(1))
    assert_equal(f.prefix(), BigRational.from_float64(tiny))
    for x in [
        Float64(0),
        -0.0,
        Float64.max_finite,
        -Float64.max_finite,
        -3.125,
        -0.75,
    ]:
        var g = LurothExpansion(x)
        assert_true(g.is_exact())
        assert_equal(g.prefix(), BigRational.from_float64(x))
    var slow = LurothExpansion(-tiny)
    assert_false(slow.is_exact())
    assert_equal(len(slow), 256)
    var full = LurothExpansion(-tiny, max_terms=1075)
    assert_true(full.is_exact())
    assert_equal(len(full), 1075)
    assert_equal(full.prefix(), BigRational.from_float64(-tiny))


def test_caps_and_errors() raises:
    var f = LurothExpansion(-0.25, max_terms=1)
    assert_equal(f.prefix(), BigRational(-1))
    assert_false(f.is_exact())
    assert_true(LurothExpansion(-1.0, max_terms=Int.max).is_exact())
    for i in [-1, 0, 2, Int.max]:
        with assert_raises(error=Failure.invalid_prefix):
            _ = f.cylinder(i)
        with assert_raises(error=Failure.invalid_prefix):
            _ = f.prefix(i)
    for x in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises(error=Failure.nonfinite_input):
            _ = LurothExpansion(x)
        with assert_raises(error=Failure.invalid_budget):
            _ = LurothExpansion(x, max_terms=0)
    var one = BigRational(1)
    with assert_raises(error=Failure.invalid_budget):
        _ = LurothExpansion(one, max_terms=-1)


def test_word_boundary_and_prefix_carry() raises:
    for bits in [31, 32, 63, 64, 65, 127]:
        var power = BigInt(1) << bits
        for offset in [-1, 0, 1]:
            var b = power + BigInt(offset)
            var x = BigRational(BigInt(1), b.copy())
            var f = LurothExpansion(x)
            assert_equal(f.digits()[1], b - BigInt(1))
            var lo, hi = f.cylinder(2)
            assert_equal(lo, x)
            assert_equal(hi, BigRational(BigInt(1), b - BigInt(1)))
        var y = BigRational(BigInt(-1), power.copy())
        var g = LurothExpansion(y)
        assert_equal(len(g), bits + 1)
        assert_equal(g.prefix(), y)
        assert_equal(g.cylinder(len(g))[1], BigRational())
    var max_word = BigInt.from_unsigned(UInt64.max)
    var z = BigRational(max_word - BigInt(2), max_word.copy())
    var h = LurothExpansion(z, max_terms=66)
    var a, b = h.cylinder(len(h))
    assert_true(a <= z and z < b)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
