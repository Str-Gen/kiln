from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import Decimal64, Decimal64Error, BigInt
from decimal64_model import rounded, terms


def test_products_and_scale() raises:
    terms(Decimal64(-123, -2) * Decimal64(20, -1), -2460, -3)
    terms(Decimal64(0, 369) * Decimal64(9, 369), 0, 369)
    terms(Decimal64(0, -398) * Decimal64(5, -398), 0, -398)
    terms(Decimal64(1, -398) * Decimal64(5, -1), 0, -398)
    terms(Decimal64(1, -398) * Decimal64(15, -1), 2, -398)
    terms(
        Decimal64(9999999999999999) * Decimal64(9999999999999999),
        9999999999999998,
        16,
    )
    with assert_raises(error=Decimal64Error.overflow):
        _ = Decimal64(1, 384) * Decimal64(10)


def test_exact_products() raises:
    var s = UInt64(92)
    for i in range(2049):
        s = s * 6364136223846793005 + 1442695040888963407
        var a = Int(s % 19999999999999999) - 9999999999999999
        s = s * 6364136223846793005 + 1442695040888963407
        var b = Int(s % 19999999999999999) - 9999999999999999
        var p = i % 601 - 301
        var q = Int((s >> 17) % 453) - 400
        q = max(-398, q)
        var x = Decimal64(a, p)
        var y = Decimal64(b, q)
        rounded(x * y, BigInt(a) * BigInt(b), p + q)
        assert_equal(y * x, x * y)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
