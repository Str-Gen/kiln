from std.testing import TestSuite, assert_raises
from datastructures import Decimal64, Decimal64Error, BigInt
from decimal64_model import terms, power10, nearest


def test_precision_and_requested_scale() raises:
    terms(Decimal64(0).quantize(-398), 0, -398)
    terms(Decimal64(1).quantize(-15), 1000000000000000, -15)
    terms(Decimal64(-125, -2).quantize(-1), -12, -1)
    terms(Decimal64(-135, -2).quantize(-1), -14, -1)
    terms(Decimal64(1, -398).quantize(369), 0, 369)
    with assert_raises(error=Decimal64Error.precision):
        _ = Decimal64(1).quantize(-16)
    for e in [Int.min, -399, 370, Int.max]:
        with assert_raises(error=Decimal64Error.invalid_quantum):
            _ = Decimal64().quantize(e)


def test_all_ties_and_idempotence() raises:
    for i in range(-1025, 1026):
        var x = Decimal64(i, -5)
        for e in range(-5, 1):
            var q = x.quantize(e)
            var expected = nearest(BigInt(i), power10(e + 5)).to_int()
            terms(q, expected, e)
            terms(q.quantize(e), expected, e)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
