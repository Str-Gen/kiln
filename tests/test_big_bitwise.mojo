from std.testing import TestSuite, assert_equal
from datastructures import BigInt


def test_native_sign_extension() raises:
    var seed = UInt64(87)
    for _ in range(4096):
        seed = seed * UInt64(6364136223846793005) + 1442695040888963407
        var x = Int(seed)
        seed = seed * UInt64(6364136223846793005) + 1442695040888963407
        var y = Int(seed)
        var a = BigInt(x)
        var b = BigInt(y)
        assert_equal((a & b).to_int(), x & y)
        assert_equal((a | b).to_int(), x | y)
        assert_equal((a ^ b).to_int(), x ^ y)
        assert_equal((~a).to_int(), ~x)


def test_negative_tail_and_unequal_lengths() raises:
    var one = BigInt(1)
    for i in [0, 1, 31, 32, 33, 63, 64, 65, 191, 256, 1024, 4097]:
        var bit = one << i
        var mask = bit - one
        assert_equal(~mask, -bit)
        assert_equal(~(-bit), mask)
        assert_equal((-bit) & mask, BigInt())
        assert_equal((-bit) | mask, -one)
        assert_equal((-bit) ^ mask, -one)
        var x = (bit << 95) + mask
        var y = -BigInt(7)
        assert_equal(~(x & y), (~x) | (~y))
        assert_equal((x ^ y) ^ y, x)
        assert_equal(x ^ x, BigInt())
        assert_equal((~x) + x, -one)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
