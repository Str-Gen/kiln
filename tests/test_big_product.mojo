from std.collections import Span
from std.testing import TestSuite, assert_equal
from datastructures import BigInt


def product(a: UInt64, b: UInt64) -> BigInt:
    var w = UInt128(a) * UInt128(b)
    var bytes = Array[UInt8, 16](fill=0)
    for i in range(16):
        bytes[i] = UInt8(w)
        w >>= 8
    return BigInt.from_magnitude(Span(bytes), big_endian=False)


def test_two_word_products() raises:
    for a in [
        UInt64(0),
        1,
        2,
        4294967295,
        4294967296,
        UInt64.max - 1,
        UInt64.max,
    ]:
        for b in [UInt64(0), 1, 17, 4294967295, 4294967297, UInt64.max]:
            var x = BigInt.from_unsigned(a)
            var y = BigInt.from_unsigned(b)
            var z = product(a, b)
            assert_equal(x * y, z)
            assert_equal((-x) * y, -z)
            assert_equal(x * (-y), -z)
            assert_equal((-x) * (-y), z)


def test_long_carries_and_unbalanced_operands() raises:
    var one = BigInt(1)
    var power = one.copy()
    var q = BigInt.from_unsigned(UInt64.max)
    for i in range(1, 2049):
        power = power + power
        if i % 31 == 0 or i % 32 == 0:
            var x = power - one
            assert_equal(x * x, power * power - power - power + one)
            assert_equal(x * q + q, power * q)
            assert_equal(q * x, x * q)
            assert_equal(x * BigInt(), BigInt())
    assert_equal((q * q).to_string(16), "fffffffffffffffe0000000000000001")


def test_factorial() raises:
    var value = BigInt(1)
    for i in range(2, 51):
        value = value * BigInt(i)
    assert_equal(
        String(value),
        "30414093201713378043612608166064768844377641568960512000000000000",
    )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
