"""Exact conditioning of sums, including regrouping and extreme cancellation."""

from std.math import inf, isnan, nan, nextafter
from std.memory import bitcast
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    BigRational,
    SpecialFunctionError as Failure,
    SummationCondition,
)


def test_empty_zero_and_cancellation() raises:
    var state = SummationCondition()
    var xs: List[Float64] = []
    state.extend[8](xs)
    assert_equal(len(state), 0)
    assert_equal(state.sum(), Float64(0))
    assert_true(isnan(state.condition_number()))
    state.push(-0.0)
    state.push(0)
    assert_equal(bitcast[.uint64](state.sum()), UInt64(0))
    assert_equal(state.l1_norm(), Float64(0))
    assert_true(isnan(state.condition_number()))
    state.push(1)
    state.push(-1)
    assert_equal(state.sum(), Float64(0))
    assert_equal(state.l1_norm(), Float64(2))
    assert_equal(state.condition_number(), inf[.float64]())
    state.push(-0.5)
    assert_equal(state.condition_number(), Float64(5))
    assert_equal(len(state), 5)


def test_exact_small_sums() raises:
    var s = UInt64(20261230)
    var state = SummationCondition()
    var total = Int(0)
    var norm = Int(0)
    for i in range(1025):
        s = 6364136223846793005 * s + 1442695040888963407
        var item = Int((s >> 32) % 257) - 128
        total += item
        norm += abs(item)
        state.push(Float64(item))
        assert_equal(len(state), i + 1)
        assert_equal(state.sum(), Float64(total))
        assert_equal(state.l1_norm(), Float64(norm))
        if total != 0:
            assert_equal(
                state.condition_number(), Float64(norm) / Float64(abs(total))
            )
    var lanes = SIMD[.float64, 4](3, -17, 15, 5)
    var xs: List[Float64] = [lanes[0], lanes[1], lanes[2], lanes[3]]
    var block = SummationCondition()
    block.extend[4](xs)
    assert_equal(block.sum(), lanes.reduce_add())
    assert_equal(block.l1_norm(), abs(lanes).reduce_add())


def test_overflow_and_rounding() raises:
    var top = Float64.max_finite
    var tiny = bitcast[.float64](UInt64(1))
    var state = SummationCondition()
    state.push(-top)
    state.push(-top)
    assert_equal(state.sum(), -inf[.float64]())
    assert_equal(state.l1_norm(), inf[.float64]())
    assert_equal(state.condition_number(), Float64(1))
    state.push(top)
    assert_equal(state.condition_number(), Float64(3))
    state.push(tiny)
    state.push(top)
    assert_equal(state.sum(), tiny)
    assert_equal(state.condition_number(), inf[.float64]())
    var tie = SummationCondition()
    tie.push(1)
    tie.push(Float64(1) / Float64(1 << 53))
    assert_equal(tie.sum(), Float64(1))
    tie.push(tiny)
    assert_equal(tie.sum(), nextafter(Float64(1), Float64(2)))
    tie.push(-1)
    assert_equal(tie.condition_number(), Float64(1 << 54))


def test_condition_midpoint_and_high_digit() raises:
    # (2 - h) / h = 2^54 - 1, exactly halfway between two doubles.
    var below = nextafter(Float64(1), Float64(0))
    var midpoint = SummationCondition()
    midpoint.push(1)
    midpoint.push(-below)
    var rounded = Float64(1 << 54)
    assert_equal(midpoint.condition_number(), rounded)
    midpoint.push(bitcast[.float64](UInt64(1)))
    assert_equal(midpoint.condition_number(), nextafter(rounded, Float64(0)))

    # Exercise carry into the last digit, then recover a tiny residue.
    var pos = SummationCondition()
    var neg = SummationCondition()
    var tiny = bitcast[.float64](UInt64(1))
    pos.push(Float64.max_finite)
    neg.push(-Float64.max_finite)
    while len(pos) <= Int.max // 8:
        pos.merge(pos.copy())
        neg.merge(neg.copy())
    var high = pos.copy()
    high.merge(pos)
    high.merge(high.copy())
    high.merge(pos)
    assert_equal(high.condition_number(), Float64(1))
    assert_equal(high.l1_norm(), inf[.float64]())
    pos.push(tiny)
    pos.merge(neg)
    assert_equal(pos.sum(), tiny)
    assert_equal(pos.condition_number(), inf[.float64]())


def test_exact_fraction_model_and_splits() raises:
    var seed = UInt64(20261230)
    for trial in range(24):
        var total = BigRational()
        var norm = BigRational()
        var xs: List[Float64] = [nan[.float64]()]
        for _ in range(1 + trial):
            seed = seed * 6364136223846793005 + 1442695040888963407
            var raw = seed
            if (raw >> 52) & 2047 == 2047:
                raw ^= UInt64(1) << 52
            var x = bitcast[.float64](raw)
            xs.append(x)
            total = total + BigRational.from_float64(x)
            norm = norm + BigRational.from_float64(abs(x))
        var ratio = abs((norm / total).to_float64())
        for split in range(1, len(xs) + 1):
            comptime for w in [1, 2, 4, 8, simd_width_of[Float64]()]:
                var left = SummationCondition()
                var right = SummationCondition()
                left.extend[w](xs[1:split])
                right.extend[w](xs[split:])
                left.merge(right)
                assert_equal(len(left), len(xs) - 1)
                assert_equal(len(right), len(xs) - split)
                assert_equal(left.sum(), total.to_float64())
                assert_equal(left.l1_norm(), norm.to_float64())
                assert_equal(left.condition_number(), ratio)


def test_atomic_failures() raises:
    var a = SummationCondition()
    a.push(2)
    for bad in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises(error=Failure.nonfinite_argument(0)):
            a.push(bad)
        for i in range(17):
            var xs = List[Float64](length=19, fill=1)
            xs[i + 1] = bad
            xs[i + 2] = bad
            comptime for w in [1, 2, 4, 8]:
                with assert_raises(error=Failure.nonfinite_argument(i)):
                    a.extend[w](xs[1:])
                assert_equal(len(a), 1)
                assert_equal(a.sum(), Float64(2))
                assert_equal(a.l1_norm(), Float64(2))
    var power = a.copy()
    var full = SummationCondition()
    while True:
        full.merge(power)
        if len(power) > Int.max // 2:
            break
        power.merge(power.copy())
    assert_equal(len(full), Int.max)
    with assert_raises(error=Failure.overflow(0)):
        full.push(-1)
    with assert_raises(error=Failure.overflow(0)):
        full.merge(a)
    var extra: List[Float64] = [nan[.float64]()]
    with assert_raises(error=Failure.overflow(0)):
        full.extend[2](extra)
    assert_equal(len(full), Int.max)
    assert_equal(full.sum(), Float64(Int.max) * 2)
    assert_equal(full.condition_number(), Float64(1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
