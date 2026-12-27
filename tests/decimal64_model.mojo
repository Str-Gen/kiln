"""Exact decimal arithmetic for tests. Use only large integer operations."""
from std.testing import assert_equal
from datastructures import Decimal64, BigInt


def power10(n: Int) raises -> BigInt:
    return BigInt.parse("1" + String("0") * n)


def terms(value: Decimal64, c: Int, e: Int) raises:
    assert_equal(value.coefficient(), c)
    assert_equal(value.exponent(), e)


def nearest(x: BigInt, d: BigInt) raises -> BigInt:
    var q, r = x.div_rem(d)
    var twice = r.magnitude() * BigInt(2)
    var _, odd = q.div_rem(BigInt(2))
    if twice > d or (twice == d and odd):
        return q + BigInt(x.sign())
    return q^


def rounded(value: Decimal64, x: BigInt, e: Int) raises:
    var digits = len(String(x.magnitude()).as_bytes())
    var drop = max(0, max(digits - 16, -398 - e))
    var q = nearest(x, power10(drop))
    var actual = e + drop
    if q.magnitude() == BigInt(10000000000000000):
        q = BigInt(q.sign() * 1000000000000000)
        actual += 1
    if actual > 369:
        var scaled = q * power10(actual - 369)
        q = scaled^
        actual = 369
    terms(value, q.to_int(), actual)
