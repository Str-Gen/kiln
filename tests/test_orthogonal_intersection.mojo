"""Positive-area intersection, materialized and allocation-free."""

from std.testing import TestSuite, assert_equal, assert_true, assert_false
from std.collections.interval import Interval
from datastructures import IntPoint, IntRect, OrthogonalPolygonSet
from overlay_model import box, ring, cells, pair, check_section, check_grid


def test_all_masks_and_areas() raises:
    var sets = List[OrthogonalPolygonSet]()
    for m in range(64):
        sets.append(OrthogonalPolygonSet.from_rectangles(cells(m)))
    for i in range(64):
        for j in range(64):
            var c = sets[i].intersection(sets[j])
            assert_true(c == sets[i & j])
            assert_equal(sets[i].intersects(sets[j]), Bool(i & j))
            assert_equal(sets[i].intersection_area(sets[j]), c.area())
            check_grid(c, i & j)


def test_touches_holes_and_boundaries() raises:
    var rings: List[List[IntPoint]] = [ring(-5, -5, 5, 5), ring(-3, -3, 3, 3)]
    var a = OrthogonalPolygonSet(rings)
    for i in range(3):
        var x = 5 if i != 0 else -3
        var y = 5 if i == 2 else -3
        var b = box(x, y, x + 6, y + 6)
        assert_false(a.intersects(b))
        assert_true(b.intersection(a).is_empty())
        assert_equal(b.intersection_area(a), 0)
    var c = box(-3, -3, 4, 4)
    assert_equal(a.intersection_area(c), 13)
    assert_true(a.intersects(c))
    assert_true(a.intersection(a) == a)
    var m = 1000000000
    var full = box(-m, -m, m, m)
    assert_equal(full.intersection_area(full), 4000000000000000000)
    assert_equal(full.intersection_area(a), a.area())
    var e = OrthogonalPolygonSet()
    assert_false(full.intersects(e))
    assert_equal(e.intersection_area(full), 0)


def test_stdlib_overlap_and_intersection() raises:
    for i in range(-7, 8):
        for j in range(i + 1, 9):
            var a = Interval[Int](i, j)
            var b = Interval[Int](-2, 3)
            var left = box(i, 0, j, 5)
            var right = box(-2, -4, 3, 1)
            assert_equal(left.intersects(right), a.overlaps(b))
            var common = left.intersection(right)
            if a.overlaps(b):
                var want = a.intersection(b)
                assert_true(common == box(want.start, 0, want.end, 1))
            else:
                assert_true(common.is_empty())


def test_independent_sections_and_distributivity() raises:
    for s in range(96):
        var (a, b) = pair(s)
        var c = box(-5, -8, 3, 6)
        var both = a.intersection(b)
        assert_true(both == b.intersection(a))
        assert_true(a.intersection(b.union(c)) == both.union(a.intersection(c)))
        assert_equal(a.area() + b.area(), a.union(b).area() + both.area())
        for x in range(-10, 16):
            var expected = a.section(x).intersection(b.section(x))
            check_section(both, x, expected)


def test_crossing_strips() raises:
    var rows = List[IntRect]()
    var cols = List[IntRect]()
    for i in range(48):
        rows.append(IntRect(0, 2 * i, 96, 2 * i + 1))
        cols.append(IntRect(2 * i, 0, 2 * i + 1, 96))
    var a = OrthogonalPolygonSet.from_rectangles(rows)
    var b = OrthogonalPolygonSet.from_rectangles(cols)
    var mosaic = a.intersection(b)
    assert_equal(a.intersection_area(b), 48 * 48)
    assert_equal(mosaic.area(), 48 * 48)
    assert_equal(mosaic.perimeter(), SIMD[.uint128, 1](4 * 48 * 48))
    assert_equal(len(mosaic.rectangles()), 48 * 48)


def test_nested_sections_in_both_orders() raises:
    for count in [1, 2, 3, 4, 7, 8, 15, 16, 17, 33, 65]:
        var rows = List[IntRect]()
        for j in range(count):
            rows.append(IntRect(-3, 3 * j, 5, 3 * j + 2))
        var a = OrthogonalPolygonSet.from_rectangles(rows)
        for extra in range(-1, 2):
            var b = box(-1, -extra, 3, count * 3 - 1 + extra)
            var expect = 4 * (2 * count - (2 if extra < 0 else 0))
            assert_equal(a.intersection_area(b), expect)
            assert_equal(b.intersection_area(a), expect)
            assert_equal(a.intersection(b).area(), expect)
            assert_true(a.intersection(b) == b.intersection(a))
            assert_equal(a.union(b).area(), a.area() + b.area() - expect)
            assert_true(b.union(a) == a.union(b))
            assert_equal(a.difference(b).area(), a.area() - expect)
            assert_equal(b.difference(a).area(), b.area() - expect)
            assert_equal(
                a.symmetric_difference(b).area(),
                a.area() + b.area() - 2 * expect,
            )


def test_long_sections_against_short_ones() raises:
    # Ratios on both sides of the switch from merging to bisection.
    var state = UInt64(317)
    var hits = 0
    var misses = 0
    for round in range(150):
        var count = 1 + round % 45
        var rows = List[IntRect]()
        for j in range(count):
            state = state * 6364136223846793005 + 1442695040888963407
            var tall = 1 + Int((state >> 33) % 3)
            rows.append(IntRect(0, 5 * j, 60, 5 * j + tall))
        var few = List[IntRect]()
        for _ in range(1 + round % 11):
            state = state * 6364136223846793005 + 1442695040888963407
            var x = Int((state >> 33) % 70) - 5
            var y = Int((state >> 43) % UInt64(5 * count + 10)) - 5
            var high = 1 + Int(state >> 55) % (3 if round & 1 else 40)
            few.append(IntRect(x, y, x + 1 + round % 4, y + high))
        var a = OrthogonalPolygonSet.from_rectangles(rows)
        var b = OrthogonalPolygonSet.from_rectangles(few)
        var both = a.intersection(b)
        assert_equal(a.intersection_area(b), both.area())
        assert_equal(b.intersection_area(a), both.area())
        assert_equal(a.intersects(b), not both.is_empty())
        assert_equal(b.intersects(a), not both.is_empty())
        assert_equal(b.is_subset(a), both == b)
        assert_true(both.is_subset(a) and both.is_subset(b))
        assert_equal(
            a.symmetric_difference_area(b), a.symmetric_difference(b).area()
        )
        hits += Int(a.intersects(b))
        misses += Int(not a.intersects(b))
    assert_true(hits > 20 and misses > 5)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
