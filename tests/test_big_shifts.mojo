from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import BigInt, BigIntError


def test_native_arithmetic_shift() raises:
    for x in [-98765, -1, 0, 1, 34567]:
        for i in range(38):
            assert_equal((BigInt(x) << i).to_int(), x << i)
            assert_equal((BigInt(x) >> i).to_int(), x >> i)
        assert_equal((BigInt(x) >> Int.max).to_int(), -1 if x < 0 else 0)


def test_boundaries_and_discarded_bits() raises:
    var one = BigInt(1)
    var x = BigInt.parse("f00000008000000000000001", 16)
    var factor = one.copy()
    for i in range(1025):
        var a = x << i
        assert_equal(a, x * factor)
        assert_equal((a >> i), x)
        assert_equal((-a) >> i, -x)
        if i:
            assert_equal(((-a) - one) >> i, -x - one)
            assert_equal((a - one) >> i, x - one)
        factor = factor + factor
    assert_equal(BigInt() << Int.max, BigInt())
    for i in [31, 32, 63, 64, 65, 257]:
        var edge = one << i
        assert_equal(((-edge) + one) >> 1, -(edge >> 1))
        assert_equal((-((edge << 32) - one)) >> 32, -edge)


def test_bad_counts() raises:
    var x = BigInt(3)
    for n in [-1, Int.min]:
        with assert_raises[BigIntError]():
            _ = x << n
        with assert_raises[BigIntError]():
            _ = x >> n
    with assert_raises[BigIntError]():
        _ = x << Int.max
    assert_equal(x.to_int(), 3)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
