"""Exact empirical peak moments without subtracting rounded levels."""

from std.math import nan, ldexp
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import ThresholdTail, StatisticsError as Failure


def test_no_peaks_and_singleton() raises:
    var a = ThresholdTail(-2)
    a.update(-2)
    a.update(-5)
    with assert_raises(error=Failure.insufficient_samples):
        _ = a.mean_excess()
    with assert_raises(error=Failure.insufficient_samples):
        _ = a.conditional_mean()
    with assert_raises(error=Failure.insufficient_samples):
        _ = a.excess_variance()
    a.update(0)
    assert_equal(a.conditional_mean(), 0.0)
    assert_equal(a.mean_excess(), 2.0)
    assert_equal(a.excess_variance(), 0.0)
    a.reset()
    a.update(1)
    assert_equal(a.mean_excess(), 3.0)


def test_every_prefix_integral_model() raises:
    comptime for side in [True, False]:
        for u in range(-4, 5):
            var a = ThresholdTail[side](Float64(u))
            var k = 0
            var total = 0
            var square = 0
            for i in range(127):
                var x = ((i + 36) * (i + 13) * 79) % 97 - 48
                a.update(Float64(x))
                if x > u if side else x < u:
                    k += 1
                    total += x
                    square += x * x
                if k:
                    assert_equal(
                        a.conditional_mean(), Float64(total) / Float64(k)
                    )
                    assert_equal(
                        a.mean_excess(),
                        Float64(abs(total - u * k)) / Float64(k),
                    )
                    assert_equal(
                        a.excess_variance(),
                        Float64(k * square - total * total) / Float64(k * k),
                    )


def test_unrounded_excess_and_large_offset() raises:
    var base = Float64(1 << 52)
    var a = ThresholdTail(base)
    var b = ThresholdTail[False](-base)
    for dx in [1, 2, 2, 2, 5]:
        a.update(base + Float64(dx))
        b.update(-base - Float64(dx))
    assert_equal(a.mean_excess(), 2.4)
    assert_equal(a.conditional_mean(), base + 2)
    assert_equal(a.excess_variance(), 1.84)
    assert_equal(a.excess_variance(), b.excess_variance())
    assert_equal(a.mean_excess(), b.mean_excess())
    assert_equal(a.conditional_mean(), -b.conditional_mean())


def test_overwide_observations_and_underflow() raises:
    var max_value = Float64.max_finite
    var a = ThresholdTail(-max_value)
    a.update(max_value)
    a.update(max_value)
    assert_equal(a.conditional_mean(), max_value)
    assert_equal(a.excess_variance(), 0.0)
    with assert_raises(error=Failure.arithmetic_overflow):
        _ = a.mean_excess()
    a.reset()
    a.update(max_value)
    a.update(-max_value / 2)
    a.update(-max_value / 2)
    assert_equal(a.mean_excess(), max_value)
    assert_equal(a.conditional_mean(), 0.0)
    with assert_raises(error=Failure.arithmetic_overflow):
        _ = a.excess_variance()
    var tiny = bitcast[.float64](UInt64(1))
    var b = ThresholdTail(0)
    b.update(tiny)
    b.update(2 * tiny)
    assert_equal(b.mean_excess(), 2 * tiny)
    assert_equal(b.excess_variance(), 0.0)


def test_order_independence_and_rollback() raises:
    var xs: List[Float64] = [
        1e90,
        3e-110,
        -7,
        4.5,
        1.3,
        1e30,
        -90,
        -1e-17,
        0.3,
        -1e90,
        7,
    ]
    var expected = ThresholdTail(-8)
    for i in range(len(xs) - 1, -1, -1):
        expected.update(xs[i])
    comptime for w in [1, 2, 4, 8, 16]:
        for n in range(len(xs) + 1):
            var a = ThresholdTail(-8)
            var b = a.copy()
            a.update_all[w](xs[:n])
            b.update_all[w](xs[n:])
            a.merge(b)
            var invalid = xs.copy()
            invalid.append(nan[.float64]())
            with assert_raises(error=Failure.nonfinite_input):
                a.update_all[w](invalid)
            assert_equal(a.conditional_mean(), expected.conditional_mean())
            assert_equal(a.mean_excess(), expected.mean_excess())
            assert_equal(a.excess_variance(), expected.excess_variance())


def test_high_digit_carries_and_full_counts() raises:
    for x in [Float64.max_finite, Float64(1.0), bitcast[.float64](UInt64(1))]:
        var a = ThresholdTail(0)
        a.update(x)
        var full = ThresholdTail(0)
        for i in range(63):
            full.merge(a)
            if i < 62:
                var b = a.copy()
                a.merge(b)
        assert_equal(full.count(), Int.max)
        assert_equal(full.mean_excess(), x)
        assert_equal(full.conditional_mean(), x)
        assert_equal(full.excess_variance(), 0.0)


def test_binary_grid_blocks_and_fallback() raises:
    for exponent in [-440, -5, 0, 45, 470]:
        var xs = List[Float64]()
        var scale = ldexp(Float64(1), Int32(exponent))
        for i in range(8260):
            xs.append(Float64((131 * i) % 511 - 191) * scale)
        comptime for side in [True, False]:
            for n in [63, 64, 65, 4095, 4096, 4097, 8257]:
                var oracle = ThresholdTail[side](-17 * scale)
                oracle.update_all[1](xs[1 : 1 + n])
                comptime for w in [2, 4, 8, 16]:
                    var acc = ThresholdTail[side](-17 * scale)
                    acc.update_all[w](xs[1 : 1 + n])
                    assert_equal(len(acc), len(oracle))
                    assert_equal(acc.mean_excess(), oracle.mean_excess())
                    assert_equal(
                        acc.excess_variance(), oracle.excess_variance()
                    )
        xs[4096] = bitcast[.float64](UInt64(1))
        xs[8191] = 1.01 * scale
        var a = ThresholdTail(0)
        var b = a.copy()
        a.update_all[1](xs)
        b.update_all[16](xs)
        assert_equal(len(a), len(b))
        assert_equal(a.conditional_mean(), b.conditional_mean())
        assert_equal(a.excess_variance(), b.excess_variance())
        var old = b.copy()
        xs[8192] = nan[.float64]()
        with assert_raises(error=Failure.nonfinite_input):
            b.update_all[8](xs)
        assert_equal(len(b), len(old))
        assert_equal(b.mean_excess(), old.mean_excess())
        assert_equal(b.excess_variance(), old.excess_variance())


def test_block_sum_outside_binary64() raises:
    for e in [-999, 1019]:
        var x = ldexp(Float64(1), Int32(e))
        var xs = List[Float64](length=4096, fill=x)
        var a = ThresholdTail(0)
        a.update_all[8](xs)
        assert_equal(a.mean_excess(), x)
        assert_equal(a.excess_variance(), 0.0)
        for _ in range(50):
            var b = a.copy()
            a.merge(b)
        assert_equal(a.conditional_mean(), x)
        assert_equal(a.excess_variance(), 0.0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
