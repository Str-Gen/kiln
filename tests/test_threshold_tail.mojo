"""Strict threshold frequencies against span predicates and prefix scans."""

from std.collections import ImmSpan
from std.math import nan, inf, nextafter
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import ThresholdTail, StatisticsError as Failure


def _above[w: SIMDLength](v: SIMD[.float64, w]) -> SIMD[.bool, w]:
    return v.gt(3)


def _below[w: SIMDLength](v: SIMD[.float64, w]) -> SIMD[.bool, w]:
    return v.lt(3)


def test_ties_and_prefixes() raises:
    comptime for side in [False, True]:
        var tail = ThresholdTail[side](3)
        var xs = List[Float64]()
        assert_equal(tail.threshold(), 3.0)
        with assert_raises(error=Failure.insufficient_samples):
            _ = tail.rate()
        for i in range(513):
            var x = Float64((17 * i * i + i * 9) % 41 - 17)
            if i % 7 == 0:
                x = 3
            tail.update(x)
            xs.append(x)
            var k = (
                ImmSpan(xs).count(_above) if side else ImmSpan(xs).count(_below)
            )
            assert_equal(len(tail), k)
            assert_equal(tail.count(), len(xs))
            assert_equal(tail.rate(), Float64(k) / Float64(len(xs)))
        tail.reset()
        assert_equal(len(tail), 0)
        assert_equal(tail.count(), 0)
        assert_equal(tail.threshold(), 3.0)


def test_selection_order_and_merge() raises:
    var xs = List[Float64]()
    for i in range(119):
        xs.append(Float64((i * i + 17 * i) % 27 - 9))
    xs[3] = nextafter(Float64(3), Float64(4))
    xs[8] = nextafter(Float64(3), Float64(2))
    comptime for side in [False, True]:
        comptime for w in [1, 2, 4, 8, 16]:
            for n in range(116):
                var a = ThresholdTail[side](3)
                var b = a.copy()
                a.update_all[w](xs[1 : 1 + n // 3])
                b.update_all[w](xs[1 + n // 3 : 1 + n])
                a.merge(b)
                var hits = a.select[w](xs[1 : 1 + n])
                var k = 0
                for j in range(1, n + 1):
                    if xs[j] > 3 if side else xs[j] < 3:
                        assert_equal(hits[k], xs[j])
                        k += 1
                assert_equal(len(hits), k)
                assert_equal(k, len(a))
                assert_equal(a.count(), n)
                if n:
                    assert_equal(a.rate(), Float64(k) / Float64(n))
                assert_equal(b.count(), n - n // 3)


def test_rejections_leave_counts_intact() raises:
    var tail = ThresholdTail(0)
    tail.update(0)
    tail.update(1)
    for x in [inf[.float64](), -inf[.float64](), nan[.float64]()]:
        with assert_raises(error=Failure.nonfinite_input):
            _ = ThresholdTail(x)
        with assert_raises(error=Failure.nonfinite_input):
            tail.update(x)
        var xs = List[Float64](length=19, fill=1)
        for i in range(19):
            xs[i] = x
            with assert_raises(error=Failure.nonfinite_input):
                tail.update_all[8](xs)
            with assert_raises(error=Failure.nonfinite_input):
                _ = tail.select[4](xs)
            xs[i] = 1
    with assert_raises(error=Failure.invalid_rule):
        tail.merge(ThresholdTail(1))
    assert_equal(tail.count(), 2)
    assert_equal(len(tail), 1)
    assert_equal(tail.rate(), 0.5)


def test_count_boundary_and_exact_frequency() raises:
    var a = ThresholdTail(0)
    a.update(0)
    a.update(1)
    for _ in range(61):
        var copy = a.copy()
        a.merge(copy)
    assert_equal(a.count(), 1 << 62)
    assert_equal(len(a), 1 << 61)
    var copy = a.copy()
    with assert_raises(error=Failure.count_overflow):
        a.merge(copy)
    assert_equal(a.count(), 1 << 62)
    assert_equal(a.rate(), 0.5)
    var p = ThresholdTail(0)
    p.update(0)
    var full = ThresholdTail(0)
    for _ in range(63):
        full.merge(p)
        if p.count() < (1 << 62):
            var twice = p.copy()
            p.merge(twice)
    assert_equal(full.count(), Int.max)
    with assert_raises(error=Failure.count_overflow):
        full.update(1)
    with assert_raises(error=Failure.count_overflow):
        full.update_all[4](List[Float64](length=1, fill=1))
    assert_equal(len(full), 0)
    assert_equal(full.rate(), 0.0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
