from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import Decimal64, Decimal64Error, BigInt
from decimal64_model import power10, rounded, terms


def test_equal_values_across_scales() raises:
    assert_true(Decimal64(0, 369) == Decimal64(0, -398))
    assert_true(Decimal64(1, -1) == Decimal64(10, -2))
    assert_true(Decimal64(-123, -2) < Decimal64(-12, -1))
    assert_true(Decimal64(1, 369) > Decimal64(9999999999999999, -398))
    assert_true(Decimal64(-1, 369) < Decimal64(-9999999999999999, -398))
    assert_true(Decimal64(0, 369) < Decimal64(1, -398))
    terms(Decimal64(1, -1) + Decimal64(20, -2), 30, -2)
    terms(Decimal64(1, 0) - Decimal64(100, -2), 0, -2)
    terms(Decimal64(0, -398) + Decimal64(1, 0), 1000000000000000, -15)


def test_extreme_alignment_and_cancellation() raises:
    var x = Decimal64(1, 384)
    terms(x - Decimal64(9999999999999999, 368), 1, 368)
    terms(x - Decimal64(5, 367), 1000000000000000, 369)
    terms(x - Decimal64(6, 367), 9999999999999999, 368)
    terms(Decimal64(1, 33) - Decimal64(9999999999999999), 1000000000000000, 18)
    var large = Decimal64(9999999999999999, 369)
    with assert_raises(error=Decimal64Error.overflow):
        _ = large + Decimal64(5, 368)
    terms(large + Decimal64(4, 368), 9999999999999999, 369)
    terms(-large + large, 0, 369)


def test_exact_aligned_integer_model() raises:
    var s = UInt64(177)
    for j in range(1537):
        s = s * 6364136223846793005 + 1442695040888963407
        var x = Int(s) % 19999999999999999 - 9999999999999999
        var a = j % 749 - 398
        s = s * 6364136223846793005 + 1442695040888963407
        var y = Int(s) % 19999999999999999 - 9999999999999999
        var b = max(-398, a + Int((s >> 12) % 37) - 18)
        if j % 7 == 0:
            b = Int((s >> 8) % 765) - 398
        if j % 13 == 0:
            x = j % 10 - 5
        var e = min(a, b)
        var left = BigInt(x) * power10(a - e)
        var right = BigInt(y) * power10(b - e)
        var p = Decimal64(x, a)
        var q = Decimal64(y, b)
        assert_equal(p < q, left < right)
        assert_equal(p == q, left == right)
        rounded(p + q, left + right, e)
        rounded(q + p, right + left, e)
        rounded(p - q, left - right, e)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
