from std.math import inf, nan, nextafter
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    RegularAxis,
    RegularHistogram,
    RebinnedHistogram,
    RebinRemainder,
    RebinFlow,
)


def _check(b: Int, f: Int, tail: RebinRemainder, flow: RebinFlow) raises:
    var axis = RegularAxis(b, -13, 17)
    var h = RegularHistogram(b, -13, 17)
    var input = List[Float64]()
    var infinity = inf[.float64]()
    for i in range(b + 1):
        var edge = Float64(-13) + Float64(30 * i) / Float64(b)
        input.append(nextafter(edge, -infinity))
        input.append(edge)
        input.append(nextafter(edge, infinity))
    input.append(-infinity)
    input.append(infinity)
    input.append(nan[.float64]())
    var refill = RebinnedHistogram(h, f, tail, flow)
    var groups = b // f + Int(b % f != 0 and tail == RebinRemainder.keep)
    var expect = List[UInt64](length=groups + 2, fill=0)
    var total = UInt64(0)
    for i in range(len(input)):
        var x = input[i]
        var weight = UInt64(i % 13 + 1)
        h.fill(x, weight)
        refill.fill(x, weight)
        total += weight
        var slot = groups
        if x < -13:
            slot = -1
        elif x < 17:
            var raw = axis.index(x).value()
            for group in range(groups):
                if group * f <= raw < (group + 1) * f:
                    slot = group
        if flow == RebinFlow.fold:
            slot = max(0, min(groups - 1, slot))
        assert_equal(refill.index(x), slot)
        expect[slot + 1] += weight
    var g = RebinnedHistogram(h, f, tail, flow)
    h.reset()
    assert_equal(len(g), groups)
    assert_equal(g.underflow(), expect[0])
    assert_equal(g.overflow(), expect[groups + 1])
    assert_equal(g.underflow(), refill.underflow())
    assert_equal(g.overflow(), refill.overflow())
    var sum = g.underflow() + g.overflow()
    for i in range(groups):
        var bounds = g.source_range(i)
        assert_equal(bounds[0], i * f)
        assert_equal(bounds[1], min(b, (i + 1) * f))
        assert_equal(g[i], expect[i + 1])
        assert_equal(g[i], refill[i])
        sum += g[i]
    assert_equal(sum, total)


def test_refill_all_factors() raises:
    for b in range(1, 33):
        for f in range(1, b + 3):
            for flow in [RebinFlow.keep, RebinFlow.fold]:
                _check(b, f, RebinRemainder.keep, flow)
                if f <= b:
                    _check(b, f, RebinRemainder.to_overflow, flow)
                if b % f == 0:
                    _check(b, f, RebinRemainder.require_exact, flow)


def test_bad_factors_and_large_factors() raises:
    var h = RegularHistogram(5, 0, 5)
    h.fill(4, 5)
    for f in [Int.min, -1, 0]:
        with assert_raises():
            _ = RebinnedHistogram(h, f, RebinRemainder.keep, RebinFlow.keep)
    with assert_raises():
        _ = RebinnedHistogram(
            h, 3, RebinRemainder.require_exact, RebinFlow.fold
        )
    with assert_raises():
        _ = RebinnedHistogram(
            h, Int.max, RebinRemainder.to_overflow, RebinFlow.keep
        )
    var g = RebinnedHistogram(h, Int.max, RebinRemainder.keep, RebinFlow.keep)
    assert_equal(len(g), 1)
    assert_equal(g[0], 5)
    assert_equal(g.source_range(0)[1], 5)
    for i in [-1, 1, Int.max]:
        with assert_raises():
            _ = g[i]
        with assert_raises():
            _ = g.source_range(i)


def test_overflow_at_each_destination() raises:
    var h = RegularHistogram(3, 0, 3)
    h.fill(1, UInt64.max)
    h.fill(0, 1)
    with assert_raises():
        _ = RebinnedHistogram(h, 2, RebinRemainder.keep, RebinFlow.keep)
    assert_equal(h[1], UInt64.max)
    h.reset()
    h.fill(2, UInt64.max)
    h.fill(3, 1)
    with assert_raises():
        _ = RebinnedHistogram(h, 2, RebinRemainder.to_overflow, RebinFlow.keep)
    with assert_raises():
        _ = RebinnedHistogram(h, 2, RebinRemainder.keep, RebinFlow.fold)
    h.reset()
    h.fill(-1, UInt64.max)
    var g = RebinnedHistogram(h, 2, RebinRemainder.keep, RebinFlow.fold)
    var snapshot = g.copy()
    with assert_raises():
        g.fill(0)
    g.fill(2)
    assert_equal(g[0], UInt64.max)
    assert_equal(g[1], 1)
    assert_equal(snapshot[1], 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
