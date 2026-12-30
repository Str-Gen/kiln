from std.math import gcd, lcm
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    checked_lcm,
    gcd_magnitude,
    modular_exponentiation,
)


def test_small_pairs() raises:
    for a in range(-48, 49):
        for b in range(-48, 49):
            var x = abs(a)
            var y = abs(b)
            var divisor = 0
            var multiple = 0
            if x == 0 and y == 0:
                divisor = 0
            else:
                for d in range(1, max(x, y) + 1):
                    if x % d == 0 and y % d == 0:
                        divisor = d
            if x != 0 and y != 0:
                for n in range(1, x * y + 1):
                    if n % x == 0 and n % y == 0:
                        multiple = n
                        break
            assert_equal(gcd_magnitude(Int64(a), Int64(b)), UInt64(divisor))
            assert_equal(checked_lcm(Int64(a), Int64(b)), UInt64(multiple))
            assert_equal(gcd_magnitude(Int64(a), Int64(b)), UInt64(gcd(a, b)))
            assert_equal(checked_lcm(Int64(a), Int64(b)), UInt64(lcm(a, b)))


def test_extrema() raises:
    var high = UInt64(1) << 63
    assert_equal(gcd_magnitude(Int64.min, 0), high)
    assert_equal(gcd_magnitude(0, Int64.min), high)
    assert_equal(gcd_magnitude(Int64.min, Int64.min), high)
    assert_equal(gcd_magnitude(Int64.min, -1), UInt64(1))
    assert_equal(gcd_magnitude(Int64.min, Int64.max), UInt64(1))
    assert_equal(checked_lcm(Int64.min, -1), high)
    assert_equal(checked_lcm(Int64.min, Int64.min), high)
    assert_equal(checked_lcm(0, Int64.min), UInt64(0))
    assert_equal(checked_lcm(Int64.max, 2), UInt64.max - 1)
    with assert_raises():
        _ = checked_lcm(Int64.min, 3)
    with assert_raises():
        _ = checked_lcm(Int64.max, Int64.max - 1)


def test_large_magnitudes_against_euclidean_remainders() raises:
    var s = UInt64(31221)
    for i in range(12000):
        s = s * 6364136223846793005 + 1442695040888963407
        var a = Int64(s)
        s = s * 6364136223846793005 + 1442695040888963407
        var b = Int64(s)
        if i % 4 == 0:
            b = Int64.min
        elif i % 4 == 1:
            var shift = Int64(i // 4 % 64)
            a <<= shift
            b <<= shift
        var x = UInt64(abs(Scalar[.int128](a)))
        var y = UInt64(abs(Scalar[.int128](b)))
        while y != 0:
            var r = x % y
            x = y
            y = r
        assert_equal(gcd_magnitude(a, b), x)
        assert_equal(gcd_magnitude(b, a), x)


def test_modular_exponentiation() raises:
    for modulus in range(1, 40):
        for base in range(-45, 46):
            var power = 1 % modulus
            for exponent in range(20):
                assert_equal(
                    modular_exponentiation(
                        Int64(base), UInt64(exponent), UInt64(modulus)
                    ),
                    UInt64(power),
                )
                # Floor remainder, nonnegative for a positive modulus.
                power = power * base % modulus
    # Fermat's little theorem for the largest prime below 2^64.
    var prime = UInt64(18446744073709551557)
    for base in [Int64.min, -3, -1, 2, 3, Int64.max]:
        assert_equal(modular_exponentiation(base, prime - 1, prime), UInt64(1))
        var residue = UInt64(base) if base > 0 else prime - (
            UInt64(0) - UInt64(base)
        )
        assert_equal(modular_exponentiation(base, prime, prime), residue)
        assert_equal(modular_exponentiation(base, 1, prime), residue)
    assert_equal(
        modular_exponentiation(2, UInt64.max, UInt64.max),
        UInt64(1) << 63,
    )
    assert_equal(modular_exponentiation(0, 0, 7), UInt64(1))
    assert_equal(modular_exponentiation(7, 560, 561), UInt64(1))
    with assert_raises():
        _ = modular_exponentiation(2, 2, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
