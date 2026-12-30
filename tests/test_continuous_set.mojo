"""All ordered insert pairs and repeated coverage through a point model."""

from std.collections.interval import Interval
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import (
    ContinuousInterval,
    ContinuousIntervalSet,
    IntervalBounds,
)
from continuous_interval_model import cases
from continuous_set_model import check


def test_all_pairs() raises:
    var all = cases()
    for a in all:
        var base = ContinuousIntervalSet[Int]()
        base.add(a[0])
        for b in all:
            var s = base.copy()
            s.add(b[0])
            check(s, a[1] | b[1])
        check(base, a[1])


def test_holes_suffix_and_snapshots() raises:
    var s = ContinuousIntervalSet[Int]()
    check(s, 0)
    for i in range(500):
        var x = 499 - i
        s.add(ContinuousInterval(x, x + 1, IntervalBounds.open))
    assert_equal(len(s), 500)
    var copy = s.ranges()
    s.add(ContinuousInterval(100, 300, IntervalBounds.closed))
    assert_equal(len(s), 299)
    var ranges = s.ranges()
    assert_true(ranges[99] == ContinuousInterval(99, 301, IntervalBounds.open))
    assert_true(ranges[100] == copy[301])
    assert_true(ranges[298] == copy[499])
    for i in range(1, 500):
        s.add(ContinuousInterval(i, i, IntervalBounds.closed))
    assert_equal(len(s), 1)
    assert_true(
        s.ranges()[0] == ContinuousInterval(0, 500, IntervalBounds.open)
    )
    assert_equal(len(copy), 500)
    var names = ContinuousIntervalSet[String]()
    names.add(ContinuousInterval(String("c"), String("z")))
    names.add(ContinuousInterval(String("a"), String("c")))
    assert_equal(names.ranges()[0].lower(), "a")
    assert_equal(names.ranges()[0].upper(), "z")


def test_stdlib_half_open() raises:
    var s = ContinuousIntervalSet[Int]()
    var oracle = List[Interval[Int]]()
    for i in range(53):
        var a = (i * 17) % 37 - 18
        var b = a + (i * 3) % 7
        oracle.append(Interval(a, b))
        s.add(ContinuousInterval(a, b))
        var items = s.ranges()
        for x in range(-20, 26):
            var expected = False
            for part in oracle:
                expected |= x in part
            var got = False
            for part in items:
                assert_equal(part.bounds(), IntervalBounds.right_open)
                got |= x in part
            assert_equal(got, expected)
    assert_true(len(s) > 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
