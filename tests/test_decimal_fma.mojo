from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import Decimal64, Decimal64Error, BigInt
from decimal64_model import rounded, terms, power10


def test_single_rounding_and_product_overflow() raises:
    var x = Decimal64(1000000000000001, -15)
    var y = Decimal64(999999999999999, -15)
    assert_equal(x * y, Decimal64(1))
    terms(x.fma(y, Decimal64(-1)), -1, -30)
    var largest = Decimal64(9999999999999999, 369)
    with assert_raises(error=Decimal64Error.overflow):
        _ = largest * Decimal64(2)
    assert_equal(largest.fma(Decimal64(2), -largest), largest)
    terms(Decimal64(1, -398).fma(Decimal64(5, -1), Decimal64(1, -398)), 2, -398)
    terms(Decimal64(1, 369).fma(Decimal64(0, 369), Decimal64(321, -6)), 321, -6)


def test_sticky_breaks_large_gap_ties() raises:
    var tiny = Decimal64(1, -398)
    var x = Decimal64(1000000000000001)
    var y = Decimal64(5)
    var z = Decimal64(10)
    var p = Decimal64(2000000000000001)
    terms(p.fma(y, tiny), 1000000000000001, 1)
    terms(p.fma(y, -tiny), 1000000000000000, 1)
    terms((-p).fma(y, tiny), -1000000000000000, 1)
    terms(x.fma(z, tiny), 1000000000000001, 1)
    terms(tiny.fma(tiny, -tiny), -1, -398)


def test_exact_product_and_addend() raises:
    var s = UInt64(15)
    for i in range(2049):
        s = s * 6364136223846793005 + 1442695040888963407
        var a = Int(s % 19999999999999999) - 9999999999999999
        s = s * 6364136223846793005 + 1442695040888963407
        var b = Int(s % 19999999999999999) - 9999999999999999
        s = s * 6364136223846793005 + 1442695040888963407
        var c = Int(s % 19999999999999999) - 9999999999999999
        var p = i % 750 - 398
        var q = Int((s >> 12) % 401) - 398
        var r = Int((s >> 38) % 749) - 398
        if i % 2 == 0:
            r = max(-398, min(352, p + q + Int((s >> 7) % 63) - 16))
        var e = min(p + q, r)
        var product = BigInt(a) * BigInt(b) * power10(p + q - e)
        var add = BigInt(c) * power10(r - e)
        var result = Decimal64(a, p).fma(Decimal64(b, q), Decimal64(c, r))
        rounded(result, product + add, e)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
