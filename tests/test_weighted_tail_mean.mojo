"""Whole-row weighted tail means over the complete binary64 range."""

from std.math import inf, nan, nextafter
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    WeightedTailStats,
    StatisticsError as Failure,
    TailStats,
)


def test_weighted_prefixes_against_integer_table() raises:
    for high in [False, True]:
        var tail = WeightedTailStats(35, upper=high)
        var xs = List[Int]()
        var ws = List[Int]()
        var order = List[Int]()
        var total = 0

        for i in range(89):
            var x = (7 * i * i + 41 * i + 18) % 39 - 19
            var w = (27 * i + 2) % 23
            tail.update(Float64(x) / 8, Float64(w) / 32)
            if w:
                order.append(len(xs))
                xs.append(x)
                ws.append(w)
                total += w
            if i % 4:
                continue

            def first(a: Int, b: Int) {imm xs, high} -> Bool:
                return xs[a] > xs[b] if high else xs[a] < xs[b]

            sort[stable=True](order, first)
            var q = tail.snapshot()
            for j in range(1, 64):
                var p = Float64(j) / 64
                var target = total * (64 - j if high else j)
                var n = 0
                var weight = 0
                var dot = 0
                while weight * 64 < target:
                    var row = order[n]
                    weight += ws[row]
                    dot += xs[row] * ws[row]
                    n += 1
                if n > len(q):
                    with assert_raises(error=Failure.insufficient_samples):
                        _ = q.whole_mean(p)
                else:
                    assert_equal(
                        q.whole_mean(p), Float64(dot) / Float64(8 * weight)
                    )


def test_exact_crossing_and_full_boundary_weight() raises:
    var a = WeightedTailStats(3)
    a.update(8, 9)
    a.update(-2, 1)
    var q = a.snapshot()
    assert_equal(q.whole_mean(nextafter(Float64(0.1), 0)), -2.0)
    assert_equal(q.whole_mean(0.1), 7.0)
    assert_equal(q.whole_mean(0.9), 7.0)
    var hi = WeightedTailStats(2, upper=True)
    hi.update(-2, 7)
    hi.update(8, 3)
    assert_equal(hi.snapshot().whole_mean(0.7), 1.0)
    assert_equal(hi.snapshot().whole_mean(nextafter(Float64(0.7), 1)), 8.0)


def test_full_products_and_cancellation() raises:
    var x = Float64.max_finite
    var tiny = bitcast[.float64](UInt64(1))
    for high in [False, True]:
        var a = WeightedTailStats(3, upper=high)
        a.update(x, x)
        a.update(-x, x)
        a.update(3, x)
        var p = Float64(0.125 if high else 0.875)
        assert_equal(a.snapshot().whole_mean(p), 1.0)
        a.reset()
        a.update(x, tiny)
        a.update(-x, tiny)
        a.update(6 * tiny, tiny)
        assert_equal(a.snapshot().whole_mean(p), 2 * tiny)
        a.reset()
        a.update(x, x)
        a.update(x, x)
        assert_equal(a.snapshot().whole_mean(p), x)


def test_halfway_subnormal_and_zero_signs() raises:
    var tiny = bitcast[.float64](UInt64(1))
    for i in range(32):
        var a = WeightedTailStats(2)
        a.update(-Float64(i) * tiny, tiny)
        a.update(-Float64(i + 1) * tiny, tiny)
        var mean = a.snapshot().whole_mean(0.75)
        assert_equal(
            bitcast[.uint64](mean), (UInt64(1) << 63) + UInt64(i + i % 2)
        )
    var z = WeightedTailStats(2)
    z.update(-0.0, 1)
    z.update(0, 1)
    assert_equal(bitcast[.uint64](z.snapshot().whole_mean(0.25)), UInt64(0))
    assert_equal(bitcast[.uint64](z.snapshot().whole_mean(0.75)), UInt64(0))


def test_constant_weights_match_unit_rows() raises:
    for high in [False, True]:
        var a = WeightedTailStats(32, upper=high)
        var b = TailStats(32, upper=high)
        for i in range(32):
            var v = Float64((17 * i + 2) % 13 - 7)
            a.update(v, 0.125)
            b.update(v)
        var q = a.snapshot()
        var t = b.snapshot()
        for i in range(1, 64):
            var p = Float64(i) / 64
            assert_equal(q.whole_mean(p), t.mean(p, fractional=False))


def test_errors_and_snapshot_lifetime() raises:
    var a = WeightedTailStats(1)
    with assert_raises(error=Failure.insufficient_samples):
        _ = a.snapshot().whole_mean(0.5)
    a.update(4)
    a.update(8)
    var q = a.snapshot()
    a.reset()
    assert_equal(q.whole_mean(0.5), 4.0)
    with assert_raises(error=Failure.insufficient_samples):
        _ = q.whole_mean(nextafter(Float64(0.5), 1))
    for p in [Float64(0), 1, nan[.float64](), inf[.float64]()]:
        with assert_raises(error=Failure.invalid_probability):
            _ = q.whole_mean(p)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
