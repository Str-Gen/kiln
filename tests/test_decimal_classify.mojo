"""Classify by mathematical magnitude independently of quantum or sign."""

from std.collections import ImmSpan
from std.math import isinf, isfinite, isnan, inf, nan
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import (
    Decimal64,
    ExtendedDecimal64 as D,
    DecimalClass as C,
    DecimalClassCounts,
    decimal_class_counts,
)


def test_all_quanta() raises:
    for q in range(-398, 370):
        for negative in [False, True]:
            assert_equal(D.zero(q, negative=negative).classify(), C.zero)
            var p = 1
            for digits in range(1, 17):
                for m in [p, 10 * p - 1]:
                    var x = D(Decimal64(-m if negative else m, q))
                    var expected = (
                        C.normal if q + digits - 1 >= -383 else C.subnormal
                    )
                    assert_equal(x.classify(), expected)
                    assert_true(
                        x.is_finite() and not x.is_nan() and not x.is_infinite()
                    )
                p *= 10


def test_threshold_and_rounding() raises:
    var p = 1
    for extra in range(16):
        var q = -383 - extra
        assert_equal(D(Decimal64(p, q)).classify(), C.normal)
        if p > 1:
            assert_equal(D(Decimal64(p - 1, q)).classify(), C.subnormal)
        p *= 10
    assert_equal(D.parse("9.999999999999995e-384").classify(), C.normal)
    assert_equal(D.parse("9.999999999999994e-384").classify(), C.subnormal)
    assert_equal(D.parse("-5e-399").classify(), C.zero)
    assert_equal(D.parse("-6e-399").classify(), C.subnormal)


def _binary(x: D, reference: Float64, category: C) raises:
    assert_equal(x.classify(), category)
    assert_equal(x.is_finite(), Bool(isfinite(reference)))
    assert_equal(x.is_infinite(), Bool(isinf(reference)))
    assert_equal(x.is_nan(), Bool(isnan(reference)))


def test_binary_overlap_and_signals() raises:
    for sign in [False, True]:
        _binary(D.zero(negative=sign), -0.0 if sign else 0.0, C.zero)
        _binary(
            D(Decimal64(-1 if sign else 1)), -1.0 if sign else 1.0, C.normal
        )
        _binary(
            D.infinity(negative=sign),
            -inf[.float64]() if sign else inf[.float64](),
            C.infinity,
        )
        for payload in [0, 1, 999999999999999]:
            _binary(D.nan(payload, negative=sign), nan[.float64](), C.quiet_nan)
            var x = D.nan(payload, negative=sign, signaling=True)
            _binary(x, nan[.float64](), C.signaling_nan)
            assert_equal(x.payload().value(), payload)
            assert_true(
                x.same_representation(
                    D.nan(payload, negative=sign, signaling=True)
                )
            )


def _check(values: ImmSpan[D, _]) raises:
    var counts = Array[Int, 6](fill=0)
    var order = [
        C.zero,
        C.normal,
        C.subnormal,
        C.infinity,
        C.quiet_nan,
        C.signaling_nan,
    ]
    for value in values:
        var c = value.classify()
        for i in range(6):
            counts[i] += Int(c == order[i])
    comptime for w in [1, 2, 4, 8, 16]:
        var x: DecimalClassCounts = decimal_class_counts[w](values)
        assert_equal(x.zeros, counts[0])
        assert_equal(x.normals, counts[1])
        assert_equal(x.subnormals, counts[2])
        assert_equal(x.infinities, counts[3])
        assert_equal(x.quiet_nans, counts[4])
        assert_equal(x.signaling_nans, counts[5])


def test_class_counts() raises:
    var values = List[D]()
    var state = UInt64(20261230)
    for i in range(2049):
        state = state * 6364136223846793005 + 1442695040888963407
        var k = Int(state >> 32) % 10
        var m = Int(state % 1000000000000000)
        var x = D.zero()
        if k == 1:
            x = D.infinity()
        elif k <= 3 and k:
            x = D.nan(m, signaling=k == 3)
        elif k > 3:
            x = D(Decimal64(m, -398 + Int(state % 19)))
        values.append(-x if i & 1 else x)
    var s = ImmSpan(values)
    for start in range(9):
        for n in range(65):
            _check(s[start : start + n])
    _check(s[1:])
    _check(s)


def test_single_class_run_boundaries() raises:
    for x in [
        D.zero(),
        D(Decimal64(1, -398)),
        D(Decimal64(-1)),
        D.infinity(),
        D.nan(888),
        D.nan(1, signaling=True),
    ]:
        var data = List[D](capacity=4098)
        for i in range(4098):
            data.append(-x if i & 1 else x)
        var span = ImmSpan(data)
        for n in [1007, 1008, 1009, 1022, 1023, 1024, 1025, 2046, 2048, 4097]:
            _check(span[1 : 1 + n])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
