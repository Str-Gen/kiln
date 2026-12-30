"""Compare complete ordered intersection components and preserve both inputs."""

from std.collections.interval import Interval
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import (
    ContinuousInterval,
    ContinuousIntervalSet,
    IntervalBounds,
)
from continuous_interval_model import cases
from continuous_set_model import check


def test_generated_sets() raises:
    var all = cases()
    var sets = List[ContinuousIntervalSet[Int]]()
    var masks = List[Int]()
    for i in range(len(all)):
        ref first = all[i]
        ref second = all[(67 * i + 55) % len(all)]
        ref cut = all[(79 * i + 17) % len(all)]
        var data = ContinuousIntervalSet[Int]()
        data.add(first[0])
        data.add(second[0])
        data.remove(cut[0])
        sets.append(data^)
        masks.append((first[1] | second[1]) & ~cut[1])
    for i in range(len(sets)):
        for j in range(len(sets)):
            check(sets[i].intersection(sets[j]), masks[i] & masks[j])
        check(sets[i].intersection(sets[i]), masks[i])
        check(sets[i], masks[i])


def test_alternating_boundaries() raises:
    var a = ContinuousIntervalSet[Int]()
    var b = ContinuousIntervalSet[Int]()
    for i in range(1024):
        a.add(ContinuousInterval(i * 4, i * 4 + 2, IntervalBounds.closed))
        b.add(ContinuousInterval(i * 4 + 2, i * 4 + 4, IntervalBounds.closed))
    var both = a.intersection(b)
    a.remove(ContinuousInterval(-1, 5000))
    assert_equal(len(both), 2047)
    var pieces = both.ranges()
    for i in range(2047):
        assert_true(pieces[i].is_singleton())
        assert_equal(pieces[i].lower(), 2 * (i + 1))
    assert_equal(len(b), 1024)
    assert_equal(len(b.intersection(a)), 0)
    var c = ContinuousIntervalSet[String]()
    c.add(ContinuousInterval(String("a"), String("z"), IntervalBounds.open))
    var d = ContinuousIntervalSet[String]()
    d.add(ContinuousInterval(String("f"), String("z"), IntervalBounds.closed))
    var out = c.intersection(d).ranges()
    assert_equal(out[0].lower(), "f")
    assert_equal(out[0].bounds(), IntervalBounds.right_open)


def test_pinned_right_open() raises:
    for size in range(1, 9):
        for offset in range(13):
            var a = ContinuousIntervalSet[Int]()
            var b = ContinuousIntervalSet[Int]()
            var x = Interval(2, 2 + size)
            var y = Interval(offset, offset + 5)
            a.add(ContinuousInterval(x.start, x.end))
            b.add(ContinuousInterval(y.start, y.end))
            var data = a.intersection(b).ranges()
            assert_equal(len(data), Int(x.overlaps(y)))
            if x.overlaps(y):
                var want = x.intersection(y)
                assert_equal(data[0].lower(), want.start)
                assert_equal(data[0].upper(), want.end)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
