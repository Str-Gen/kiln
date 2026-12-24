"""Portmanteau statistic from direct lag products and integer chi tails."""

from std.collections import ImmSpan
from std.math import ceil, erfc, exp, inf, log, nan, sqrt
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import (
    StatisticsError,
    LjungBoxResult,
    ljung_box,
    autocorrelation,
)


def _near(x: Float64, y: Float64) raises:
    assert_true(abs(x - y) <= 3e-12 * (1 + abs(y)), String(x, " vs ", y))


def _reference(v: ImmSpan[Float64, _], lags: Int) -> Float64:
    var n = len(v)
    var s = Float64(0)
    for x in v:
        s += x
    # Keep deviations multiplied by n for dyadic fixtures.
    var den = Float64(0)
    var total = Float64(0)
    for k in range(lags + 1):
        var num = Float64(0)
        for i in range(k, n):
            num += (v[i] * Float64(n) - s) * (v[i - k] * Float64(n) - s)
        if k == 0:
            den = num
        else:
            total += num * num / Float64(n - k)
    return Float64(n * (n + 2)) * total / (den * den)


def _upper(q: Float64, df: Int) -> Float64:
    var x = q / 2
    var e = exp(-x)
    var p = e
    var a = Float64(1)
    var term = e
    if df % 2:
        a = 0.5
        p = erfc(sqrt(x))
        term = 2 * sqrt(x / Float64(3.141592653589793)) * e
    else:
        term *= x
    while a < Float64(df) / 2:
        p += term
        a += 1
        term *= x / a
    return p


def _check(r: LjungBoxResult, q: Float64, d: Int, k: Int) raises:
    _near(r.statistic, q)
    assert_equal(r.lags, k)
    assert_equal(r.degrees_of_freedom, d)
    _near(r.p_value, _upper(q, d))


def test_exact_four_observations_and_adjustment() raises:
    var x: List[Float64] = [1, 2, 3, 4]
    _check(ljung_box(x, 1), 0.5, 1, 1)
    _check(ljung_box(x), 1.58, 2, 2)
    _check(ljung_box(x, 2, 1), 1.58, 1, 2)
    _check(ljung_box(x, 3), 6.44, 3, 3)
    _check(ljung_box(ImmSpan(x)[:2]), 2, 1, 1)


def test_dyadic_uneven_subspans_and_modes() raises:
    var s = UInt64(41)
    var x = List[Float64]()
    for _ in range(266):
        s = s * 6364136223846793005 + 1442695040888963407
        x.append(Float64(Int((s >> 31) % 17) - 8) / 2)
    for n in [3, 4, 5, 7, 8, 9, 15, 16, 17, 33, 65, 123, 257]:
        var v = ImmSpan(x)[1 : n + 1]
        var k = Int(ceil(log(Float64(n))))
        assert_equal(ljung_box(v).lags, k)
        for lags in [1, 2, k, n - 1]:
            var q = _reference(v, lags)
            var c = autocorrelation(v, lags)
            var total = Float64(0)
            for i in range(1, lags + 1):
                total += c[i] * c[i] / Float64(n - i)
            _near(total * Float64(n * (n + 2)), q)
            comptime for w in [1, 2, 4, 8]:
                _check(ljung_box[w](v, lags), q, lags, lags)
                _check(ljung_box[w](v, lags, lags - 1), q, 1, lags)


def test_direct_small_tail_and_translation_invariance() raises:
    var x = List[Float64]()
    var y = List[Float64]()
    for i in range(256):
        x.append(Float64(1 - 2 * (i % 2)))
        y.append(Float64(4503599627370496) + x[i])
    var r = ljung_box[4](x, 2)
    var t = ljung_box(y, 2)
    _near(r.statistic, t.statistic)
    assert_true(r.p_value > 0 and r.p_value < 1e-80)
    _near(r.p_value / exp(-r.statistic / 2), 1)
    _near(t.p_value / r.p_value, 1)


def test_subnormal_survivor() raises:
    var x = List[Float64]()
    for i in range(716):
        x.append(Float64(1 - 2 * (i % 2)))
    var r = ljung_box[4](x, 2)
    var q = Float64(1433) - Float64(6) / 716
    _near(r.statistic, q)
    var root = exp(-q / 4)
    assert_true(r.p_value > 0)
    _near(r.p_value / (root * root), 1)


def test_large_lag_tail_and_extreme_scale() raises:
    var x = List[Float64]()
    for i in range(191):
        x.append(Float64((17 * i * i + i + 3) % 211 - 105))
    var v = ImmSpan(x)
    for k in [32, 65, 100, 150, 189]:
        _check(ljung_box[8](x, k), _reference(v, k), k, k)
    var m = Float64.max_finite
    var big: List[Float64] = [m, -m, 0, -m, m]
    var small: List[Float64] = [1, -1, 0, -1, 1]
    _near(ljung_box[2](big, 4).statistic, ljung_box(small, 4).statistic)


def test_nulls_and_invalid_inputs() raises:
    var a: List[Float64] = [1, 2, 3]
    for k in [0, -2, 3, 4]:
        with assert_raises(error=StatisticsError.invalid_lag):
            _ = ljung_box(a, k)
    for fit in [-1, 2, 4]:
        with assert_raises(error=StatisticsError.invalid_fit):
            _ = ljung_box[2](a, 2, fit)
    for i in range(2):
        with assert_raises(error=StatisticsError.insufficient_samples):
            _ = ljung_box(ImmSpan(a)[:i])
    var c: List[Float64] = [4, 4, 4]
    with assert_raises(error=StatisticsError.constant_sample):
        _ = ljung_box(c)
    for x in [inf[.float64](), nan[.float64]()]:
        a[1] = x
        with assert_raises(error=StatisticsError.nonfinite_input):
            _ = ljung_box(a)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
