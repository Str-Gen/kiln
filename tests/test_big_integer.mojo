from std.collections import Set
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import BigInt, BigIntError


def test_native_integer_boundaries() raises:
    for x in [Int.min, Int.min + 1, -1, 0, 1, Int.max - 1, Int.max]:
        var a = BigInt(x)
        assert_equal(a.to_int(), x)
        assert_equal(String(a), String(x))
        assert_equal(a.sign(), Int(x > 0) - Int(x < 0))
        assert_equal((-a).magnitude(), a.magnitude())
        assert_equal(a - a, BigInt())
        assert_equal(-(-a), a)
        assert_equal(Bool(a), x != 0)
    var max = BigInt.from_unsigned(UInt64.max)
    assert_equal(String(max), "18446744073709551615")
    assert_equal(max + BigInt(1), -BigInt(Int.min) - BigInt(Int.min))
    with assert_raises[BigIntError]():
        _ = max.to_int()
    with assert_raises[BigIntError]():
        _ = (BigInt(Int.min) - BigInt(1)).to_int()
    assert_equal(BigInt().bit_length(), 0)
    assert_equal(BigInt(Int.min).bit_length(), 64)


def test_carry_borrow_and_key_identity() raises:
    var power = BigInt(1)
    var seen = Set[BigInt]()
    var one = BigInt(1)
    for bits in range(1025):
        var x = power - one
        var y = x + one
        assert_equal(x.bit_length(), bits)
        assert_equal(y, power)
        assert_true(-power < -x and power > x and power >= x)
        assert_false(x > power)
        assert_equal(x - y, -one)
        assert_false(y in seen)
        seen.add(y.copy())
        assert_true(power in seen)
        power = power + power
    assert_true(-BigInt() == BigInt())
    assert_equal(len(seen), 1025)


def test_signed_model() raises:
    var seed = UInt64(20261227)
    for _ in range(4096):
        seed = seed * UInt64(6364136223846793005) + 1442695040888963407
        var a = Int(seed) >> 2
        seed = seed * UInt64(6364136223846793005) + 1442695040888963407
        var b = Int(seed) >> 2
        var left = BigInt(a)
        var right = BigInt(b)
        assert_equal((left + right).to_int(), a + b)
        assert_equal((left - right).to_int(), a - b)
        assert_equal(left < right, a < b)
        assert_equal(left == right, a == b)
        assert_equal(left.to_int(), a)
        assert_equal(right.to_int(), b)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
