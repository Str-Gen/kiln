from std.testing import TestSuite, assert_true, assert_equal
from datastructures import (
    BigInt,
    DivisionRounding,
    UnsignedResidual,
    WideIntegerError,
    rounded_product_div_rem,
    rounded_div_rem,
)
from wide_model import exact, operands, rounded_ratio, rounding_rules


def check(x: UInt128, y: UInt128, d: UInt128) raises:
    var p = exact(x) * exact(y)
    var b = exact(d)
    var top = exact(UInt128.max)
    for rule in rounding_rules():
        var want = rounded_ratio(p, b, rule)
        var q: UInt128
        var r: UnsignedResidual
        try:
            q, r = rounded_product_div_rem(x, y, d, rule)
        except err:
            assert_equal(err, WideIntegerError.overflow)
            assert_true(want > top)
            continue
        assert_equal(exact(q), want)
        var residual = p - want * b
        assert_equal(exact(r.magnitude), residual.magnitude())
        assert_equal(r.negative, residual < BigInt(0))
        assert_equal(r.wrapped(), x * y - q * d)
        if p <= top:
            var u, v = rounded_div_rem(x * y, d, rule)
            assert_equal(q, u)
            assert_equal(r.wrapped(), v.wrapped())


def test_overwide_signed_residual_and_overflow() raises:
    var m = UInt128.max
    var u, v = rounded_product_div_rem(
        UInt128(1), UInt128(1), m, DivisionRounding.up
    )
    assert_true(u == 1 and v.negative and v.magnitude == m - 1)
    check(m - 1, m - 1, m - 2)
    check(m, m, m)
    check(m, m, m - 1)
    check(m, m, UInt128(1))
    check(m, UInt128(0), m)
    for i in range(10):
        check(UInt128(i), UInt128(7), UInt128(2))


def test_estimate_boundaries() raises:
    # First quotient estimate reaches the radix, then examples
    # requiring one and two corrections in normalized long division.
    var m = UInt128.max
    var limb = UInt128(UInt64.max)
    check(m - 1, m, m)
    check(m - 1, limb, m)
    check(m, limb, (UInt128(1) << 127) + limb)
    for k in range(1, 64):
        var d = ((UInt128(1) << 127) + limb) >> UInt128(k)
        check(m, limb >> UInt128(k), d)


def test_divisor_digits() raises:
    var seed = UInt64(20261230)
    for i in range(384):
        var a = operands(seed)
        var b = operands(seed)
        var d = operands(seed)
        if i % 3 == 0:
            b >>= 64
            d >>= 64
        if i % 3 == 1:
            d = (UInt128(1) << UInt128(i % 128)) + UInt128(i % 5) - 2
        check(a, b, d if d else UInt128(1))


def test_divisor_first() raises:
    try:
        _ = rounded_product_div_rem(UInt128.max, UInt128.max, UInt128(0))
    except err:
        assert_equal(err, WideIntegerError.division_by_zero)
        return
    assert_true(False)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
