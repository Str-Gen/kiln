"""Growth in both directions keeps prior values at their old coordinates."""

from std.collections import Dict
from std.math import nan
from std.testing import TestSuite, assert_equal, assert_raises, assert_false
from datastructures import (
    GrowingIntegerAxis as Axis,
    GrowingHistogram,
    HistogramError as Failure,
    WeightedBins,
    MixedAxes,
)


def test_axis_and_snapshots() raises:
    var a = Axis(3, 5)
    assert_false(a.has_underflow())
    assert_false(a.has_overflow())
    var frozen = MixedAxes[Axis]((a,))
    assert_equal(a.index(-1), -1)
    assert_equal(a.index(5), 2)
    var step = a.update(0)
    assert_equal(step.index, 0)
    assert_equal(step.shift, 3)
    step = a.update(7)
    assert_equal(step.index, 7)
    assert_equal(step.shift, -3)
    step = a.update(6)
    assert_equal(step.index, 6)
    assert_equal(step.shift, 0)
    assert_equal(a.low(), 0)
    assert_equal(a.high(), 8)
    assert_equal(len(a), 8)
    for i in range(len(a)):
        assert_equal(a.index(i), i)
    assert_equal(frozen.indices((7,))[0], 2)


def test_sequence_against_dict() raises:
    var h = GrowingHistogram[Axis](Axis(-2, 3), 512)
    var counts = Dict[Int, UInt64]()
    var low = -2
    var high = 3
    for i in range(1200):
        var x = ((i * 41 + 37) % 401) - 200
        if i < 128:
            x = i if i % 2 else -i
        var inc = UInt64(i % 13)
        var s = h.fill(x, inc)
        counts[x] = counts.get(x, UInt64(0)) + inc
        assert_equal(
            s.shift, low - x if x < low else (high - x - 1 if x >= high else 0)
        )
        low = min(low, x)
        high = max(high, x + 1)
        assert_equal(h.axis().low(), low)
        assert_equal(h.axis().high(), high)
        assert_equal(len(h), high - low)
        assert_equal(s.index, x - low)
        assert_equal(h.index(x), s.index)
        for j in range(len(h)):
            assert_equal(h.at(j), counts.get(low + j, UInt64(0)))
    var snapshot = h.copy()
    _ = h.fill(-300)
    assert_equal(snapshot.axis().low(), -200)
    assert_equal(h.axis().low(), -300)
    assert_equal(h.at(0), UInt64(1))
    with assert_raises(error=Failure.invalid_index):
        _ = snapshot.at(-1)
    with assert_raises(error=Failure.invalid_index):
        _ = h.at(len(h))


def test_checked_growth() raises:
    with assert_raises(error=Failure.invalid_axis):
        _ = Axis(5, 5)
    with assert_raises(error=Failure.invalid_axis):
        _ = Axis(Int.min, Int.max)
    var a = Axis(Int.min + 1, Int.min + 3)
    assert_equal(a.update(Int.min).shift, 1)
    assert_equal(a.low(), Int.min)
    var b = Axis(Int.max - 2, Int.max)
    assert_equal(b.update(Int.max - 3).shift, 1)
    with assert_raises(error=Failure.storage_bounds):
        _ = b.update(Int.max)
    assert_equal(b.high(), Int.max)
    with assert_raises(error=Failure.storage_bounds):
        _ = a.update(Int.max - 1)
    assert_equal(len(a), 3)
    with assert_raises(error=Failure.storage_bounds):
        _ = GrowingHistogram[Axis](a, 2)
    var h = GrowingHistogram[Axis](Axis(1, 2), 5)
    _ = h.fill(-1, UInt64.max)
    with assert_raises(error=Failure.count_overflow):
        _ = h.fill(-1)
    for x in [Int.min, -4, 4, Int.max]:
        with assert_raises(error=Failure.storage_bounds):
            _ = h.fill(x)
        assert_equal(len(h), 3)
        assert_equal(h.at(0), UInt64.max)
    _ = h.fill(3)
    assert_equal(len(h), 5)
    assert_equal(h.at(4), UInt64(1))


def test_weighted_transaction() raises:
    var h = GrowingHistogram[Axis, WeightedBins](Axis(0, 1), 50)
    _ = h.fill(5, -3)
    _ = h.fill(-4, 1.25)
    _ = h.fill(5, 4)
    assert_equal(h.at(9).sum_weights, 1.0)
    with assert_raises(error=Failure.invalid_weight):
        _ = h.fill(-25, nan[.float64]())
    with assert_raises(error=Failure.weight_overflow):
        _ = h.fill(11, 1e308)
    assert_equal(len(h), 10)
    assert_equal(h.at(0).sum_weights, 1.25)
    assert_equal(h.at(9).sum_weights, 1.0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
