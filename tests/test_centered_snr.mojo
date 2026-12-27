from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import inf, isfinite, nan
from datastructures import (
    StatisticsError,
    CenteredSNR,
    oracle_snr,
    SignalToNoise,
)


def _check(actual: SignalToNoise, expected: SignalToNoise) raises:
    assert_true(
        abs(actual.ratio - expected.ratio) <= 5e-13 * max(1.0, expected.ratio)
    )
    assert_true(abs(actual.decibels - expected.decibels) < 5e-12)


def test_offset_and_splits() raises:
    var x = List[Float64]()
    var y = List[Float64]()
    var s = CenteredSNR()
    for i in range(67):
        var v = 4398046511104.0 + Float64((47 * i + 1) % 109 - 54) / 8
        x.append(v)
        y.append(v + Float64(i % 13 - 6) / 16)
        s.update(v, y[i])
    var r = oracle_snr[1, True](x, y)
    _check(s.result(), r)
    for i in range(len(x) + 1):
        comptime for w in [1, 2, 4, 8]:
            var a = CenteredSNR()
            var b = CenteredSNR()
            a.update_all[w](x[:i], y[:i])
            b.update_all[w](x[i:], y[i:])
            a.merge(b)
            assert_equal(a.count(), len(x))
            _check(a.result(), r)
    s.reset()
    assert_equal(s.count(), 0)


def test_singular_and_scaling() raises:
    var s = CenteredSNR()
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = s.result()
    s.update(5, 5)
    with assert_raises(error=StatisticsError.zero_power):
        _ = s.result()
    var c = s.copy()
    c.update(5, 7)
    assert_equal(c.result().decibels, -inf[.float64]())
    s.update(7, 7)
    assert_equal(s.result().ratio, inf[.float64]())
    s.reset()
    s.update(0, 1e-150)
    s.update(1e150, 1e150)
    assert_equal(s.result().ratio, inf[.float64]())
    assert_true(isfinite(s.result().decibels))


def test_rollback() raises:
    var s = CenteredSNR()
    s.update(5, 3)
    s.update(6, 7)
    var r = s.result()
    var x: List[Float64] = [1, 3, 4, 5]
    var y: List[Float64] = [1, 2, 3, nan[.float64]()]
    with assert_raises(error=StatisticsError.nonfinite_input):
        s.update_all[4](x, y)
    with assert_raises(error=StatisticsError.length_mismatch):
        s.update_all(x[:1], y)
    with assert_raises(error=StatisticsError.arithmetic_overflow):
        s.update(0, 1e-280)
    with assert_raises(error=StatisticsError.arithmetic_overflow):
        s.update(0, Float64.max_finite)
    assert_equal(s.count(), 2)
    _check(s.result(), r)


def test_lost_variation_and_merge_failure() raises:
    var a = CenteredSNR()
    var b = CenteredSNR()
    a.update(0, 0)
    b.update(1e-300, 1e-300)
    with assert_raises(error=StatisticsError.arithmetic_overflow):
        a.merge(b)
    with assert_raises(error=StatisticsError.arithmetic_overflow):
        a.update(1e-300, 1e-300)
    var x: List[Float64] = [0, 1e-300]
    with assert_raises(error=StatisticsError.arithmetic_overflow):
        a.update_all[2](x, x)
    assert_equal(a.count(), 1)
    assert_equal(b.count(), 1)
    var s = CenteredSNR()
    s.update(0, 1e150)
    s.update(1e-150, 1e150)
    assert_equal(s.result().ratio, 0.0)
    assert_true(isfinite(s.result().decibels))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
