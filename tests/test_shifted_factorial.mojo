"""Exact signed consecutive factors and zero crossings."""

from std.math import perm
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    BigInt,
    CountingError as Failure,
    big_factorial,
    falling_factorial,
    rising_factorial,
)


def test_pinned_permutations() raises:
    for x in range(21):
        for k in range(x + 1):
            assert_equal(falling_factorial(x, k), BigInt(perm(x, k)))
            assert_equal(rising_factorial(x - k + 1, k), BigInt(perm(x, k)))
    for k in [0, 1, 2, 20, 127, 900]:
        assert_equal(rising_factorial(1, k), big_factorial(k))
        assert_equal(falling_factorial(k, k), big_factorial(k))


def test_signed_products() raises:
    for x in range(-48, 49):
        var up = BigInt(1)
        var down = BigInt(1)
        for k in range(65):
            assert_equal(rising_factorial(x, k), up)
            assert_equal(falling_factorial(x, k), down)
            assert_equal(rising_factorial(BigInt(x), k), up)
            assert_equal(falling_factorial(BigInt(x), k), down)
            var reflected = falling_factorial(-x, k)
            if k % 2:
                assert_equal(up, -reflected)
            else:
                assert_equal(up, reflected)
            up = up * BigInt(x + k)
            down = down * BigInt(x - k)


def test_machine_boundaries_and_wide_bases() raises:
    for x in [Int.min, Int.min + 1, Int.max - 1, Int.max]:
        var up = BigInt(1)
        var down = BigInt(1)
        for k in range(36):
            assert_equal(rising_factorial(x, k), up)
            assert_equal(falling_factorial(x, k), down)
            up = up * (BigInt(x) + BigInt(k))
            down = down * (BigInt(x) - BigInt(k))
    for bits in [63, 64, 127, 128, 255, 400]:
        var first = BigInt(1) << bits
        for sign in [-1, 1]:
            var x = first * BigInt(sign)
            var up = BigInt(1)
            var down = BigInt(1)
            for k in range(21):
                assert_equal(rising_factorial(x, k), up)
                assert_equal(falling_factorial(x, k), down)
                assert_equal(
                    rising_factorial(x, k, max_bits=up.bit_length()), up
                )
                with assert_raises(error=Failure.output_limit):
                    _ = falling_factorial(x, k, max_bits=down.bit_length() - 1)
                up = up * (x + BigInt(k))
                down = down * (x - BigInt(k))


def test_zero_factor_preflight() raises:
    assert_equal(rising_factorial(0, 0), BigInt(1))
    assert_equal(falling_factorial(0, 0), BigInt(1))
    assert_equal(rising_factorial(-123, Int.max, max_bits=0), BigInt())
    assert_equal(falling_factorial(Int.max - 1, Int.max, max_bits=0), BigInt())
    assert_equal(rising_factorial(BigInt(-2), 3, max_bits=0), BigInt())
    assert_equal(falling_factorial(BigInt(2), 3, max_bits=0), BigInt())
    with assert_raises(error=Failure.output_limit):
        _ = falling_factorial(Int.max, Int.max)
    with assert_raises(error=Failure.output_limit):
        _ = rising_factorial(Int.min, Int.max)
    var large = BigInt(1) << 80
    with assert_raises(error=Failure.output_limit):
        _ = rising_factorial(large, Int.max, max_bits=Int.max)
    with assert_raises(error=Failure.output_limit):
        _ = falling_factorial(large, Int.max, max_bits=Int.max)
    assert_equal(falling_factorial(large, 0, max_bits=1), BigInt(1))


def test_errors_and_budget_order() raises:
    var big = BigInt(1) << 190
    for k in [Int.min, -1]:
        with assert_raises(error=Failure.invalid_budget):
            _ = rising_factorial(0, k, max_bits=k)
        with assert_raises(error=Failure.negative_order):
            _ = falling_factorial(5, k)
        with assert_raises(error=Failure.negative_order):
            _ = rising_factorial(big, k)
    with assert_raises(error=Failure.output_limit):
        _ = rising_factorial(0, 0, max_bits=0)
    with assert_raises(error=Failure.output_limit):
        _ = falling_factorial(big, 1, max_bits=190)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
