"""Exact factorials by recurrence, parity and prime valuations."""

from std.math import factorial
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    BigInt,
    CountingError as Failure,
    big_factorial,
    double_factorial,
)


def test_pinned_factorial() raises:
    for i in range(21):
        assert_equal(big_factorial(i), BigInt(factorial(i)))
    assert_equal(big_factorial(21).to_string(), "51090942171709440000")
    assert_equal(double_factorial(0), BigInt(1))
    assert_equal(double_factorial(1), BigInt(1))
    assert_equal(double_factorial(9), BigInt(945))


def test_recurrence_parity_and_product() raises:
    var fac = BigInt(1)
    var odd = BigInt(1)
    var even = BigInt(1)
    for i in range(1, 386):
        fac = fac * BigInt(i)
        if i % 2:
            odd = odd * BigInt(i)
        else:
            even = even * BigInt(i)
        assert_equal(big_factorial(i), fac)
        assert_equal(double_factorial(i), odd.copy() if i % 2 else even.copy())
        assert_equal(double_factorial(i) * double_factorial(i - 1), fac)
    for n in [0, 1, 16, 31, 32, 63, 64, 256, 1024]:
        assert_equal(double_factorial(2 * n), big_factorial(n) << n)


def test_prime_valuations() raises:
    for n in [17, 199, 521, 1024, 4096]:
        var x = big_factorial(n)
        for p in [2, 3, 5, 7, 17, 257]:
            var j = n
            var expected = 0
            while j >= p:
                j //= p
                expected += j
            var divisor = BigInt(1)
            for _ in range(expected):
                divisor = divisor * BigInt(p)
            var q, r = x.div_rem(divisor)
            assert_equal(r, BigInt())
            assert_equal(Bool(q % BigInt(p)), True)
    assert_equal(big_factorial(1000).bit_length(), 8530)


def test_bit_budget_edges() raises:
    for i in [0, 1, 2, 7, 20, 21, 31, 64, 65, 123, 999]:
        var f = big_factorial(i)
        var d = double_factorial(i)
        assert_equal(big_factorial(i, max_bits=f.bit_length()), f)
        assert_equal(double_factorial(i, max_bits=d.bit_length()), d)
        with assert_raises(error=Failure.output_limit):
            _ = big_factorial(i, max_bits=f.bit_length() - 1)
        with assert_raises(error=Failure.output_limit):
            _ = double_factorial(i, max_bits=d.bit_length() - 1)
    for n in [Int.max - 1, Int.max]:
        with assert_raises(error=Failure.output_limit):
            _ = big_factorial(n, max_bits=Int.max)
        with assert_raises(error=Failure.output_limit):
            _ = double_factorial(n, max_bits=Int.max)


def test_invalid_arguments() raises:
    for n in [-1, Int.min]:
        with assert_raises(error=Failure.negative_index):
            _ = big_factorial(n)
        with assert_raises(error=Failure.negative_index):
            _ = double_factorial(n)
        with assert_raises(error=Failure.invalid_budget):
            _ = big_factorial(n, max_bits=n)
        with assert_raises(error=Failure.invalid_budget):
            _ = double_factorial(n, max_bits=n)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
