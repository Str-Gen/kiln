"""Aperiodic cross-correlation with both ends and signed lags."""

from std.collections import ImmSpan
from std.math import nan, abs
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import (
    ConvolutionPlan,
    linear_correlation,
    FFTError as Failure,
)
from signal_product_model import samples, check


def direct(a: ImmSpan[Float64, _], b: ImmSpan[Float64, _]) -> List[Float64]:
    var y = List[Float64]()
    if len(a) and len(b):
        for lag in range(1 - len(a), len(b)):
            var total: Float64 = 0
            for j in range(max(0, -lag), min(len(a), len(b) - lag)):
                total += a[j] * b[j + lag]
            y.append(total)
    return y^


def test_lag_order() raises:
    var a = samples(131, 3)
    var b = samples(132, 11)
    comptime for w in [1, 2, 4, 8]:
        var p = ConvolutionPlan[w](258)
        for n in [0, 1, 2, 3, 7, 8, 11, 15, 16, 19, 32, 63, 64, 127, 128, 129]:
            for m in [0, 1, 2, 4, 5, 8, 31, 66, 103, 130]:
                var x = a[1 : n + 1]
                var y = b[2 : m + 2]
                var expected = direct(x, y)
                check(linear_correlation[w](x, y), expected)
                check(p.correlate(y, x), direct(y, x))
                var dst = List[Float64](length=len(expected) + 2, fill=42)
                p.correlate_into(x, y, dst[1 : len(dst) - 1])
                check(dst[1 : len(dst) - 1], expected)
                assert_equal(dst[0], 42.0)
                assert_equal(dst[len(dst) - 1], 42.0)
    assert_equal(a, samples(131, 3))
    assert_equal(b, samples(132, 11))


def test_impulses_singletons_and_self() raises:
    var x: List[Float64] = [1, 2, 4]
    var impulse: List[Float64] = [1]
    var rev: List[Float64] = [4, 2, 1]
    assert_equal(linear_correlation(x, impulse), rev)
    assert_equal(linear_correlation(impulse, x), x)
    var y = samples(4099, 9)
    var v = linear_correlation(y, y)
    var power: Float64 = 0
    for t in y:
        power += t * t
    assert_true(abs(v[4098] - power) < 1e-9)
    for i in range(len(y)):
        assert_true(abs(v[i] - v[len(v) - i - 1]) < 1e-9)


def test_errors_and_reuse() raises:
    var p = ConvolutionPlan(3)
    var a: List[Float64] = [2, 3]
    var b: List[Float64] = [1e308, 1e308]
    var dst: List[Float64] = [7, 8, 9]
    var saved = dst.copy()
    var empty = List[Float64]()
    with assert_raises(error=Failure.length):
        _ = p.correlate(a, saved)
    with assert_raises(error=Failure.length):
        p.correlate_into(a, a, dst[1:])
    with assert_raises(error=Failure.overflow):
        p.correlate_into(b, a, dst)
    b[0] = nan[.float64]()
    assert_equal(linear_correlation(b, empty), empty)
    assert_equal(p.correlate(empty, b), empty)
    with assert_raises(error=Failure.nonfinite_input):
        p.correlate_into(a, b, dst)
    assert_equal(dst, saved)
    p.correlate_into(a, a, dst)
    check(dst, direct(a, a))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
