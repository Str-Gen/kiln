from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import Decimal64, Decimal64Error, BigInt
from decimal64_model import rounded, terms


def test_limits_carry_and_ties() raises:
    terms(Decimal64(), 0, 0)
    terms(Decimal64(42, -3), 42, -3)
    terms(Decimal64(0, Int.max), 0, 369)
    terms(Decimal64(0, Int.min), 0, -398)
    terms(Decimal64(10000000000000005), 1000000000000000, 1)
    terms(Decimal64(-10000000000000015), -1000000000000002, 1)
    terms(Decimal64(99999999999999995), 1000000000000000, 2)
    terms(Decimal64(1, 384), 1000000000000000, 369)
    terms(Decimal64(9999999999999999, 369), 9999999999999999, 369)
    for exponent in [385, 1000, Int.max]:
        with assert_raises(error=Decimal64Error.overflow):
            _ = Decimal64(1, exponent)
    with assert_raises(error=Decimal64Error.overflow):
        _ = Decimal64(99999999999999995, 368)


def test_underflow_and_subnormals() raises:
    terms(Decimal64(1, -398), 1, -398)
    terms(Decimal64(5, -399), 0, -398)
    terms(Decimal64(-15, -399), -2, -398)
    terms(Decimal64(25, -399), 2, -398)
    terms(Decimal64(251, -400), 3, -398)
    terms(Decimal64(-Int.max, Int.min), 0, -398)
    terms(Decimal64(14999999999999999, -414), 1, -398)
    terms(Decimal64(25000000000000001, -414), 3, -398)


def test_construction_against_big_integers() raises:
    var s = UInt64(15)
    for j in range(1025):
        s = s * 6364136223846793005 + 1442695040888963407
        var n = Int(s)
        if j == 0:
            n = Int.min
        if j == 1:
            n = Int.max
        var e = j % 780 - 416
        rounded(Decimal64(n, e), BigInt(n), e)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
