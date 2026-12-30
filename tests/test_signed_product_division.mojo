from std.testing import TestSuite, assert_true, assert_equal
from std.memory import bitcast
from datastructures import (
    WideIntegerError,
    rounded_product_div_rem,
    rounded_div_rem,
)
from wide_model import exact, operands, rounded_ratio, rounding_rules


def check(x: Int128, y: Int128, d: Int128) raises:
    var p = exact(x) * exact(y)
    var b = exact(d)
    var low = exact(Int128.min)
    var high = exact(Int128.max)
    for rule in rounding_rules():
        var want = rounded_ratio(p, b, rule)
        var q: Int128
        var r: Int128
        try:
            q, r = rounded_product_div_rem(x, y, d, rule)
        except err:
            assert_equal(err, WideIntegerError.overflow)
            assert_true(want < low or want > high)
            continue
        assert_equal(exact(q), want)
        assert_equal(exact(r), p - want * b)
        if p >= low and p <= high:
            var u, v = rounded_div_rem(x * y, d, rule)
            assert_equal(q, u)
            assert_equal(r, v)


def test_ties_and_rounding_overflow() raises:
    var m = Int128.max
    for x in range(-5, 6):
        for d in range(-4, 5):
            if d:
                check(Int128(x), Int128(3), Int128(d))
    check(m - 1, m - 1, m - 2)
    check(-m, m, m - 1)
    check(Int128.min, Int128.min, Int128.min)
    check(Int128.min, Int128(-1), Int128(1))
    check(Int128.min, Int128(-1), Int128(-1))
    check(Int128.min, Int128(0), Int128.min)
    check(Int128(1), Int128(1), Int128.min)


def test_full_products() raises:
    var seed = UInt64(20261230)
    for i in range(384):
        var a = bitcast[.int128](operands(seed))
        var b = bitcast[.int128](operands(seed))
        var c = bitcast[.int128](operands(seed))
        if i % 3 == 0:
            b >>= 64
            c >>= 64
        if i % 3 == 1:
            c = Int128(1) << Int128(i % 127)
        check(a, b, c if c else Int128(1))


def test_division_by_zero_first() raises:
    try:
        _ = rounded_product_div_rem(Int128.min, Int128.min, Int128(0))
    except err:
        assert_equal(err, WideIntegerError.division_by_zero)
        return
    assert_true(False)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
