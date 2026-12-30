"""Exact binomial coefficients by Pascal, independent divisions and identities."""

from std.math import comb
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    BigInt,
    big_factorial,
    CountingError as Failure,
    binomial_coefficient as choose,
)
from datastructures.exact_counting import (
    _PRIME_BITS,
    _choose_primes,
    _choose_steps,
)


def test_pinned_comb() raises:
    for n in range(67):
        for k in range(n + 3):
            assert_equal(choose(n, k), BigInt(comb(n, k)))
    assert_equal(choose(100, 50).to_string(), "100891344545564193334812497256")


def test_pascal_rows_and_sum() raises:
    var row = List[BigInt]()
    row.append(BigInt(1))
    for n in range(137):
        var total = BigInt()
        for k in range(n + 1):
            var x = choose(n, k)
            assert_equal(x, row[k])
            assert_equal(x, choose(n, n - k))
            total = total + x
        assert_equal(total, BigInt(1) << n)
        row.append(BigInt())
        for i in range(n + 1, 0, -1):
            row[i] = row[i] + row[i - 1]


def test_divisibility_and_wide_indices() raises:
    for n in [
        67,
        257,
        1000,
        4294967295,
        4294967296,
        4294967297,
        Int.max - 1,
        Int.max,
    ]:
        var x = BigInt(1)
        for k in range(min(n // 2, 120)):
            var dividend = x * BigInt(n - k)
            var q, r = dividend.div_rem(BigInt(k + 1))
            assert_equal(r, BigInt())
            assert_equal(choose(n, k + 1), q)
            assert_equal(choose(n, n - k - 1), q)
            x = q^
    assert_equal(choose(Int.max, 1), BigInt(Int.max))
    assert_equal(choose(Int.max, Int.max), BigInt(1))
    assert_equal(choose(0, Int.max, max_bits=0), BigInt())


def test_word_group_boundaries() raises:
    for n in [
        61,
        62,
        63,
        64,
        127,
        128,
        255,
        256,
        1023,
        1024,
        65535,
        65536,
        65537,
    ]:
        var x = BigInt(1)
        for k in range(1, 25):
            var q, r = (x * BigInt(n - k + 1)).div_rem(BigInt(k))
            assert_equal(r, BigInt())
            assert_equal(choose(n, k, max_bits=q.bit_length()), q)
            with assert_raises(error=Failure.output_limit):
                _ = choose(n, k, max_bits=q.bit_length() - 1)
            x = q^


def test_large_central_and_budgets() raises:
    var x = choose(4096, 2048)
    assert_equal(x, choose(4095, 2047) * BigInt(2))
    assert_equal(x, choose(4096, 2048, max_bits=x.bit_length()))
    for n in [0, 1, 2, 20, 66, 67, 128, 1000]:
        var k = n // 2
        var f = choose(n, k)
        assert_equal(choose(n, k, max_bits=f.bit_length()), f)
        with assert_raises(error=Failure.output_limit):
            _ = choose(n, k, max_bits=f.bit_length() - 1)
    with assert_raises(error=Failure.output_limit):
        _ = choose(Int.max, Int.max // 2)
    with assert_raises(error=Failure.output_limit):
        _ = choose(Int.max, 64, max_bits=128)
    with assert_raises(error=Failure.output_limit):
        _ = choose(Int.max, 1, max_bits=62)


def test_invalid_arguments() raises:
    for i in [Int.min, -1]:
        with assert_raises(error=Failure.invalid_budget):
            _ = choose(i, i, max_bits=i)
        with assert_raises(error=Failure.negative_index):
            _ = choose(i, 0)
        with assert_raises(error=Failure.negative_index):
            _ = choose(0, i)


def test_factored_against_recurrence() raises:
    for n in [2, 3, 10, 100, 511, 512, 1000, 65535, 65536, 4294967295]:
        for r in [1, 2, 3, 4, 5, 25, 31, 32, 64, 100, 113, 128, 250, 500]:
            if r > n // 2:
                continue
            assert_equal(_choose_primes(n, r), _choose_steps(n, r))
    # Both sides of the cutoff agree with one more division step.
    for n in [1000, 4096, 100000, 4294967295]:
        var width = BigInt(n).bit_length()
        var cut = _PRIME_BITS // width
        for r in range(cut - 1, min(cut + 3, n // 2)):
            var q, rest = (choose(n, r) * BigInt(n - r)).div_rem(BigInt(r + 1))
            assert_equal(rest, BigInt())
            assert_equal(choose(n, r + 1), q)
            with assert_raises(error=Failure.output_limit):
                _ = choose(n, r + 1, max_bits=q.bit_length() - 1)


def test_large_pascal_and_factorial_identities() raises:
    for n, k in [(5000, 2400), (20011, 9000), (1 << 40, 700)]:
        assert_equal(choose(n, k) + choose(n, k + 1), choose(n + 1, k + 1))
    var top = big_factorial(3000)
    var bottom = big_factorial(1300) * big_factorial(1700)
    assert_equal(choose(3000, 1300) * bottom, top)
    assert_equal(choose(3000, 1700) * bottom, top)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
