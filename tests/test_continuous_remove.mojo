"""Isolated endpoints, bridge removal, adversarial cut sequences."""

from std.testing import TestSuite, assert_equal, assert_true
from datastructures import (
    ContinuousInterval,
    ContinuousIntervalSet,
    IntervalBounds,
)
from continuous_interval_model import cases, Endpoint
from continuous_set_model import check
from std.memory import ArcPointer


def test_all_single_cuts() raises:
    var all = cases()
    for a in all:
        var base = ContinuousIntervalSet[Int]()
        base.add(a[0])
        for cut in all:
            var s = base.copy()
            s.remove(cut[0])
            check(s, a[1] & ~cut[1])


def test_generated_edits() raises:
    var all = cases()
    var state = Int(23)
    var s = ContinuousIntervalSet[Int]()
    var mask = 0
    for _ in range(12000):
        state = (state * 48271) % 2147483647
        ref q = all[state % len(all)]
        if state % 11 < 5:
            s.add(q[0])
            mask |= q[1]
        else:
            s.remove(q[0])
            mask &= ~q[1]
        check(s, mask)


def test_multiple_components_and_generic() raises:
    var s = ContinuousIntervalSet[Int]()
    for i in range(1200):
        s.add(ContinuousInterval(4 * i, 4 * i + 2, IntervalBounds.closed))
    s.remove(ContinuousInterval(402, 4200, IntervalBounds.closed))
    var items = s.ranges()
    assert_equal(len(items), 251)
    assert_true(items[100] == ContinuousInterval(400, 402))
    assert_true(
        items[101] == ContinuousInterval(4200, 4202, IntervalBounds.left_open)
    )
    assert_equal(items[250].lower(), 4796)
    s.remove(ContinuousInterval(Int.min, Int.max, IntervalBounds.closed))
    assert_equal(len(s), 0)
    var counts = ArcPointer(0)
    var raw = ContinuousInterval(
        Endpoint(0, counts.copy()),
        Endpoint(4, counts.copy()),
        IntervalBounds.closed,
    )
    var cut = ContinuousInterval(
        Endpoint(0, counts.copy()),
        Endpoint(4, counts.copy()),
        IntervalBounds.open,
    )
    var set = ContinuousIntervalSet[Endpoint]()
    set.add(raw)
    set.remove(cut)
    var ends = set.ranges()
    assert_equal(len(ends), 2)
    assert_true(ends[0].is_singleton())
    assert_true(ends[1].is_singleton())
    assert_equal(ends[0].lower().rank, 0)
    assert_equal(ends[1].upper().rank, 4)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
