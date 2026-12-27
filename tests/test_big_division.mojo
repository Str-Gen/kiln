from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import BigInt, BigIntError


def check(a: BigInt, b: BigInt) raises:
    var q, r = a.div_rem(b)
    assert_equal(q * b + r, a)
    assert_true(r.magnitude() < b.magnitude())
    assert_true(not r or r.sign() == a.sign())
    var f, t = a.floor_div_rem(b)
    assert_equal(f * b + t, a)
    assert_true(t.magnitude() < b.magnitude())
    assert_true(not t or t.sign() == b.sign())
    assert_equal(a // b, f)
    assert_equal(a % b, t)


def test_native_sign_cases() raises:
    for x in range(-95, 96):
        for d in range(-24, 25):
            if d == 0:
                continue
            var a = BigInt(x)
            var b = BigInt(d)
            var q, r = a.div_rem(b)
            var n = abs(x) // abs(d)
            if (x < 0) != (d < 0):
                n = -n
            assert_equal(q.to_int(), n)
            assert_equal(r.to_int(), x - n * d)
            assert_equal((a // b).to_int(), x // d)
            assert_equal((a % b).to_int(), x % d)
    var a = BigInt(Int.min)
    assert_equal(a // BigInt(-1), -a)
    with assert_raises[BigIntError]():
        _ = a.div_rem(BigInt())
    with assert_raises[BigIntError]():
        _ = BigInt() // BigInt()
    with assert_raises[BigIntError]():
        _ = a % BigInt()
    assert_equal(a.to_int(), Int.min)


def test_quotient_estimate_and_add_back() raises:
    var one = BigInt(1)
    # A leading estimate of one with a matching prefix and smaller
    # low digit must add the divisor back after trial subtraction.
    var radix = BigInt.from_unsigned(4294967296)
    for hex in [
        "100000001",
        "80000000ffffffff",
        "ffffffffffffffff",
        "800000000000000000000001",
        "80000000ffffffffffffffff",
        "ffffffff0000000100000001",
        "10000000000000001",
    ]:
        var b = BigInt.parse(hex, 16)
        var a = b * radix + b - one
        var q, r = a.div_rem(b)
        assert_equal(q, radix)
        assert_equal(r, b - one)
        for k in [one.copy(), radix - one, radix + one, radix * radix - one]:
            var n = b * k + one
            check(n, b)
            check(-n, b)
            check(n, -b)
            check(-n, -b)
            assert_equal(n // b, k)
            assert_equal(b // n, BigInt())


def test_large_quotient_reconstruction() raises:
    var seed = UInt64(20261227)
    var dividend = BigInt(1)
    for i in range(1, 132):
        seed = seed * UInt64(6364136223846793005) + 1442695040888963407
        dividend = dividend * BigInt.from_unsigned(seed | 1) + BigInt(i)
        var divisor = BigInt.from_unsigned(seed | 1)
        check(dividend, divisor)
        check(-dividend, -divisor)
        check(dividend, dividend)
        check(dividend, BigInt(7))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
