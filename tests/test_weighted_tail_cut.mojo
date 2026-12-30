"""Exact weighted cuts against stable stdlib sorting and integer ranks."""

from std.math import inf, isinf, nan, nextafter
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    WeightedTailStats,
    StatisticsError as Failure,
    TailStats,
)


def test_stable_sorted_model_every_prefix() raises:
    for upper in [False, True]:
        var tail = WeightedTailStats(23, upper=upper)
        var keys = List[Int]()
        var mass = List[Int]()
        var total = 0
        for i in range(125):
            var x = (i * i + 17 * i + 5) % 13 - 6
            var w = (7 * i + 11) % 17
            tail.update(Float64(x), Float64(w) / 4)
            if w:
                keys.append(x)
                mass.append(w)
                total += w
            var q = tail.snapshot()
            assert_equal(q.count(), len(keys))
            assert_equal(len(q), min(len(keys), 23))
            assert_equal(q.total_weight(), Float64(total) / 4)
            var order = List[Int]()
            for j in range(len(keys)):
                order.append(j)

            def before(a: Int, b: Int) {imm keys, upper} -> Bool:
                return keys[a] > keys[b] if upper else keys[a] < keys[b]

            sort[stable=True](order, before)
            for k in range(1, 32):
                var p = Float64(k) / 32
                var target = total * (32 - k if upper else k)
                var prefix = 0
                var rank = 0
                while prefix * 32 < target:
                    prefix += mass[order[rank]]
                    rank += 1
                if rank > len(q):
                    with assert_raises(error=Failure.insufficient_samples):
                        _ = q.cut(p)
                else:
                    var idx = order[rank - 1]
                    var cut = q.cut(p)
                    assert_equal(cut.rank, rank)
                    assert_equal(cut.index, idx)
                    assert_equal(cut.weight, Float64(mass[idx]) / 4)
                    assert_equal(cut.value, Float64(keys[idx]))
                    assert_equal(q.quantile(p), cut.value)


def test_unit_weights_and_cache_misses() raises:
    for upper in [False, True]:
        var a = WeightedTailStats(9, upper=upper)
        var b = TailStats(9, upper=upper)
        for i in range(16):
            var x = Float64((i * 7) % 16)
            a.update(x)
            b.update(x)
        var x = a.snapshot()
        var y = b.snapshot()
        for i in range(1, 10):
            var p = Float64(16 - i if upper else i) / 16
            assert_equal(x.quantile(p), y.quantile(p))
            assert_equal(x.cut(p).rank, i)
        with assert_raises(error=Failure.insufficient_samples):
            _ = x.quantile(0.25 if upper else 0.75)


def test_binary_probability_is_exact() raises:
    var low = WeightedTailStats(2)
    low.update(1, 1)
    low.update(2, 9)
    var tenth = Float64(0.1)
    # This binary approximation is just above 1/10, although
    # multiplying it by ten in Float64 rounds the product to one.
    assert_equal(tenth * 10, 1.0)
    assert_equal(low.snapshot().quantile(tenth), 2.0)
    assert_equal(low.snapshot().quantile(nextafter(tenth, 0)), 1.0)
    var high = WeightedTailStats(2, upper=True)
    high.update(1, 7)
    high.update(2, 3)
    var p = Float64(0.7)
    assert_equal(high.snapshot().quantile(p), 1.0)
    assert_equal(high.snapshot().quantile(nextafter(p, 1)), 2.0)
    var third = WeightedTailStats(3)
    third.update(1, 1)
    third.update(2, 2)
    var r = Float64(1) / 3
    assert_equal(third.snapshot().quantile(r), 1.0)
    assert_equal(third.snapshot().quantile(nextafter(r, 1)), 2.0)


def test_full_exponent_range_and_exact_complement() raises:
    var tiny = bitcast[.float64](UInt64(1))
    var peak = Float64.max_finite
    var a = WeightedTailStats(3)
    a.update(0, peak)
    a.update(1, peak)
    assert_true(isinf(a.total_weight()))
    assert_equal(a.snapshot().quantile(0.5), 0.0)
    a.update(2, tiny)
    var q = a.snapshot()
    assert_true(isinf(q.total_weight()))
    assert_equal(q.quantile(0.5), 1.0)
    assert_equal(q.quantile(nextafter(Float64(0.5), 0)), 0.0)
    a.reset()
    a.update(0, tiny)
    a.update(1, 1)
    assert_equal(a.snapshot().quantile(tiny), 1.0)
    for k in [1, 2]:
        var high = WeightedTailStats(2, upper=True)
        high.update(0, Float64(k) * tiny)
        high.update(1, 1)
        assert_equal(high.snapshot().quantile(tiny), Float64(2 - k))
    a.reset()
    a.update(-1, tiny)
    a.update(-2, 3 * tiny)
    assert_equal(a.total_weight(), 4 * tiny)
    assert_equal(a.snapshot().quantile(0.75), -2.0)


def test_equal_values_keep_first_observations() raises:
    for upper in [False, True]:
        var a = WeightedTailStats(3, upper=upper)
        a.update(8, 0)
        a.update(-0.0, 1)
        a.update(0, 2)
        a.update(0, 3)
        a.update(0, 4)
        var q = a.snapshot()
        assert_equal(q.count(), 4)
        var first = q.cut(0.9375 if upper else 0.0625)
        assert_equal(first.index, 0)
        assert_equal(bitcast[.uint64](first.value), UInt64(1) << 63)
        assert_equal(q.cut(0.5).index, 2)
        a.update(Float64(1 if upper else -1), 2)
        assert_equal(a.snapshot().cut(0.75 if upper else 0.25).index, 0)
        with assert_raises(error=Failure.insufficient_samples):
            _ = a.snapshot().cut(0.5)


def test_independent_snapshots_copies_and_reset() raises:
    var a = WeightedTailStats(1)
    a.update(10, 3)
    a.update(12, 1)
    var b = a.copy()
    var q = a.snapshot()
    var spare = q.copy()
    a.update(1, 8)
    b.reset()
    assert_equal(b.count(), 0)
    assert_equal(len(b), 0)
    assert_equal(b.total_weight(), 0.0)
    assert_equal(q.cut(0.75).value, 10.0)
    with assert_raises(error=Failure.insufficient_samples):
        _ = q.cut(nextafter(Float64(0.75), 1))
    q = a.snapshot()
    assert_equal(q.cut(0.5).value, 1.0)
    assert_equal(spare.cut(0.5).value, 10.0)
    b.update(3, 1)
    assert_equal(b.snapshot().cut(0.5).index, 0)


def test_invalid_updates_and_queries() raises:
    for capacity in [-1, 0, Int.max]:
        with assert_raises(error=Failure.invalid_window):
            _ = WeightedTailStats(capacity)
    var a = WeightedTailStats(1)
    a.update(1, 0)
    with assert_raises(error=Failure.insufficient_samples):
        _ = a.snapshot().cut(0.5)
    for p in [Float64(0), -0.1, 1, 1.1, nan[.float64](), inf[.float64]()]:
        with assert_raises(error=Failure.invalid_probability):
            _ = a.snapshot().cut(p)
    a.update(3, 1)
    for bad in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises(error=Failure.nonfinite_input):
            a.update(bad, 0)
        with assert_raises(error=Failure.nonfinite_input):
            a.update(2, bad)
    with assert_raises(error=Failure.invalid_weight):
        a.update(2, -1)
    assert_equal(a.count(), 1)
    assert_equal(a.total_weight(), 1.0)
    assert_equal(a.snapshot().quantile(0.5), 3.0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
