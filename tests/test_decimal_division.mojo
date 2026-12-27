from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import Decimal64, Decimal64Error, BigInt
from decimal64_model import terms, power10, nearest


def test_exact_and_repeating() raises:
    terms(Decimal64(1) / Decimal64(8), 125, -3)
    terms(Decimal64(-100, -2) / Decimal64(2), -50, -2)
    terms(Decimal64(100, 0) / Decimal64(2), 50, 0)
    terms(Decimal64(0, -398) / Decimal64(2, 20), 0, -398)
    terms(Decimal64(1) / Decimal64(3), 3333333333333333, -16)
    terms(Decimal64(-2) / Decimal64(3), -6666666666666667, -16)
    terms(Decimal64(1, -398) / Decimal64(2), 0, -398)
    terms(Decimal64(3, -398) / Decimal64(2), 2, -398)
    terms(Decimal64(5, -398) / Decimal64(-2), -2, -398)
    for i in [0, -5, 18]:
        with assert_raises(error=Decimal64Error.division_by_zero):
            _ = Decimal64(i) / Decimal64()
    with assert_raises(error=Decimal64Error.overflow):
        _ = Decimal64(1, 384) / Decimal64(1, -398)


def test_nearest_rational_at_finest_grid() raises:
    var s = UInt64(72)
    for j in range(1537):
        s = s * 6364136223846793005 + 1442695040888963407
        var a = Int(s % 19999999999999999) - 9999999999999999
        s = s * 6364136223846793005 + 1442695040888963407
        var b = Int(s % 9999999999999999) + 1
        if j % 5 == 0:
            b = j % 43 + 1
        var e = j % 749 - 398
        var f = Int((s >> 23) % 386)
        f = min(369, f)
        var x = Decimal64(a, e)
        var y = Decimal64(b, f)
        var q = x / y
        var places = e - f - q.exponent()
        var top = BigInt(a) * power10(max(places, 0))
        var bottom = BigInt(b) * power10(max(-places, 0))
        assert_equal(nearest(top, bottom), BigInt(q.coefficient()))
        if q.exponent() > -398 and abs(q.coefficient()) < 1000000000000000:
            assert_equal(BigInt(q.coefficient()) * bottom, top)
        if q.coefficient() != 0:
            assert_true((q < Decimal64()) == (a < 0))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
