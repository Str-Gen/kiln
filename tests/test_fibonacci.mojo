"""Exact indexed Fibonacci numbers and independent consecutive pairs."""

from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    BigInt,
    CountingError as Failure,
    binomial_coefficient,
    fibonacci,
    fibonacci_pair,
)


def test_sequential_recurrence() raises:
    var a = BigInt()
    var b = BigInt(1)
    for n in range(1537):
        var x, y = fibonacci_pair(n)
        assert_equal(x, a)
        assert_equal(y, b)
        assert_equal(fibonacci(n), a)
        var next = a + b
        a = b^
        b = next^
    assert_equal(fibonacci(93).to_string(), "12200160415121876738")
    assert_equal(fibonacci(100).to_string(), "354224848179261915075")


def test_independent_binomial_diagonal() raises:
    # Count tilings of length n by units and dominoes.
    for n in range(201):
        var count = BigInt()
        for k in range(n // 2 + 1):
            count = count + binomial_coefficient(n - k, k)
        assert_equal(fibonacci(n + 1), count)


def test_doubling_and_cassini() raises:
    for n in [1, 2, 63, 92, 93, 94, 185, 512, 1023, 2048, 8191, 50000]:
        var a, b = fibonacci_pair(n)
        var even, odd = fibonacci_pair(2 * n)
        assert_equal(even, a * ((b + b) - a))
        assert_equal(odd, a * a + b * b)
        assert_equal((b - a) * b - a * a, BigInt(-1 if n % 2 else 1))
        assert_equal(fibonacci(2 * n + 2), even + odd)
    assert_equal(fibonacci(100000).bit_length(), 69424)


def test_exact_bit_limits() raises:
    assert_equal(fibonacci(0, max_bits=0), BigInt())
    with assert_raises(error=Failure.output_limit):
        _ = fibonacci_pair(0, max_bits=0)
    for n in [1, 2, 3, 11, 45, 92, 93, 94, 183, 300, 1024, 4096]:
        var f, g = fibonacci_pair(n)
        assert_equal(fibonacci(n, max_bits=f.bit_length()), f)
        var a, b = fibonacci_pair(n, max_bits=g.bit_length())
        assert_equal(a, f)
        assert_equal(b, g)
        with assert_raises(error=Failure.output_limit):
            _ = fibonacci(n, max_bits=f.bit_length() - 1)
        with assert_raises(error=Failure.output_limit):
            _ = fibonacci_pair(n, max_bits=g.bit_length() - 1)
    for n in [Int.max - 1, Int.max]:
        with assert_raises(error=Failure.output_limit):
            _ = fibonacci(n)
        with assert_raises(error=Failure.output_limit):
            _ = fibonacci_pair(n)


def test_invalid_arguments() raises:
    for n in [Int.min, -1]:
        with assert_raises(error=Failure.invalid_budget):
            _ = fibonacci(n, max_bits=n)
        with assert_raises(error=Failure.negative_index):
            _ = fibonacci_pair(n)
        with assert_raises(error=Failure.negative_index):
            _ = fibonacci(n)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
