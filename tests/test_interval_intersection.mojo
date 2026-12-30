"""All ordered endpoint pairs, with copies counted separately."""
from std.collections.interval import Interval
from std.memory import ArcPointer
from std.testing import TestSuite, assert_true, assert_equal
from datastructures import ContinuousInterval, IntervalBounds
from continuous_interval_model import cases, samples


def test_all_intersections() raises:
    var all = cases()
    for a in all:
        ref x = a[0]
        for b in all:
            ref y = b[0]
            var mask = a[1] & b[1]
            assert_equal(x.overlaps(y), mask != 0)
            var z = x.intersection(y)
            assert_equal(z.lower(), max(x.lower(), y.lower()))
            assert_equal(z.upper(), min(x.upper(), y.upper()))
            assert_equal(z.is_empty(), mask == 0)
            assert_equal(samples(z), mask)
            assert_true(x.covers(z) and y.covers(z))
            assert_true(z == y.intersection(x))


def test_pinned_right_open() raises:
    for a in range(-4, 5):
        for b in range(a + 1, 5):
            var x = ContinuousInterval(a, b)
            var xx = Interval(a, b)
            for c in range(-4, 5):
                for d in range(c + 1, 5):
                    var y = ContinuousInterval(c, d)
                    var yy = Interval(c, d)
                    assert_equal(x.overlaps(y), xx.overlaps(yy))
                    if xx.overlaps(yy):
                        var expected = xx.intersection(yy)
                        var z = x.intersection(y)
                        assert_equal(z.lower(), expected.start)
                        assert_equal(z.upper(), expected.end)
                        assert_equal(z.bounds(), IntervalBounds.right_open)


@fieldwise_init
struct Endpoint(Comparable, Copyable, Movable):
    var rank: Int
    var copies: ArcPointer[Int]

    def __init__(out self, *, copy: Self):
        self.rank = copy.rank
        self.copies = copy.copies.copy()
        self.copies[] += 1

    def __lt__(self, other: Self) -> Bool:
        return self.rank < other.rank

    def __eq__(self, other: Self) -> Bool:
        return self.rank == other.rank


def test_ownership() raises:
    var n = ArcPointer(0)
    var x = ContinuousInterval(
        Endpoint(Int.min, n), Endpoint(Int.max, n), IntervalBounds.closed
    )
    var y = ContinuousInterval(
        Endpoint(Int.max, n), Endpoint(Int.max, n), IntervalBounds.closed
    )
    assert_true(x.overlaps(y))
    assert_equal(n[], 0)
    var z = x.intersection(y)
    assert_equal(n[], 2)
    assert_true(z.is_singleton())
    assert_equal(z.lower().rank, Int.max)
    assert_true(y.covers(z))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
