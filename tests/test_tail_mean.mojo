from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import isfinite
from datastructures import TailStats, StatisticsError


def test_fractional_sample_mass() raises:
    var low = TailStats(3)
    var high = TailStats(3, upper=True)
    for x in [10, 2, -1, 7, 5, 11]:
        low.update(Float64(x))
        high.update(Float64(x))
    var a = low.snapshot()
    var b = high.snapshot()
    assert_equal(a.mean(0.25), 0.0)
    assert_equal(a.mean(0.25, fractional=False), 0.5)
    assert_true(abs(b.mean(0.75) - 16.0 / 1.5) < 1e-14)
    assert_equal(b.mean(0.75, fractional=False), 10.5)
    assert_equal(a.mean(0.5), 2.0)
    assert_equal(a.mean(0.5, fractional=False), 2.0)
    assert_equal(a.mean(1e-300), -1.0)
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = b.mean(0.25)
    with assert_raises(error=StatisticsError.invalid_probability):
        _ = b.mean(0)


def test_extreme_values_and_cancellation() raises:
    var a = TailStats(5)
    for _ in range(5):
        a.update(1.7e308)
    var q = a.snapshot()
    assert_equal(q.mean(0.8), 1.7e308)
    assert_equal(q.mean(0.75), 1.7e308)
    a.reset()
    for x in [Float64(1e15), Float64(0.25), Float64(-1e15), Float64(2e15)]:
        a.update(x)
    assert_true(abs(a.snapshot().mean(0.75) - 0.25 / 3) < 1e-15)


def test_increasing_tail_means_and_reflection() raises:
    var a = TailStats(64)
    var b = TailStats(64, upper=True)
    for k in range(128):
        var x = Float64((k * 313) % 43 - 19)
        a.update(x)
        b.update(-x)
    var l = a.snapshot()
    var r = b.snapshot()
    var last = Float64(-20)
    for j in range(1, 129):
        var p = Float64(j) / 256
        var mean = l.mean(p)
        assert_true(last <= mean and mean <= l.quantile(p))
        assert_equal(mean, -r.mean(1 - p))
        last = mean


def test_overflow_rescaling_for_distinct_values() raises:
    var a = TailStats(4)
    for x in [
        Float64(1e308),
        Float64(1.2e308),
        Float64(1.4e308),
        Float64(1.6e308),
    ]:
        a.update(x)
    var q = a.snapshot()
    assert_true(abs(q.mean(0.75) / 1.2e308 - 1) < 1e-15)
    assert_true(abs(q.mean(0.625) / 1.16e308 - 1) < 1e-15)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
