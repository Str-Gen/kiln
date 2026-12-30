"""Ordered region subtraction, containment and nested holes."""

from std.testing import TestSuite, assert_equal, assert_true, assert_false
from std.collections.interval import Interval
from datastructures import (
    IntPoint,
    IntRect,
    PointLocation,
    OrthogonalPolygonSet,
)
from overlay_model import check_grid, cells, ring, box, pair, check_section


def test_ordered_masks_and_inclusion() raises:
    var sets = List[OrthogonalPolygonSet]()
    for m in range(64):
        sets.append(OrthogonalPolygonSet.from_rectangles(cells(m)))
    for i in range(64):
        for j in range(64):
            var c = sets[i].difference(sets[j])
            var mask = i & (~j)
            assert_true(c == sets[mask])
            check_grid(c, mask)
            assert_equal(sets[i].is_subset(sets[j]), mask == 0)
            assert_equal(sets[i].difference_area(sets[j]), c.area())


def test_nested_cutouts() raises:
    var full = box(-5, -5, 5, 5)
    var center = box(-3, -3, 3, 3)
    var island = box(-1, -1, 1, 1)
    var result = full.difference(center.difference(island))
    var rings: List[List[IntPoint]] = [
        ring(-5, -5, 5, 5),
        ring(-3, -3, 3, 3),
        ring(-1, -1, 1, 1),
    ]
    assert_true(result == OrthogonalPolygonSet(rings))
    assert_true(result.is_subset(full))
    assert_false(full.is_subset(result))
    assert_false(center.is_subset(result))
    assert_true(island.is_subset(result))
    assert_true(island.difference(result).is_empty())
    assert_equal(result.locate(IntPoint(3, 0)), PointLocation.boundary)
    assert_equal(result.locate(IntPoint(2, 0)), PointLocation.outside)
    assert_equal(result.locate(IntPoint(0, 0)), PointLocation.inside)
    assert_true(result.difference(result).is_empty())
    assert_true(result.is_subset(result))
    var e = OrthogonalPolygonSet()
    assert_true(e.is_subset(result))
    assert_false(result.is_subset(e))
    assert_true(result == result.difference(e))


def test_stdlib_membership_and_edge_only() raises:
    var base = Interval[Int](0, 8)
    var a = box(0, 0, 8, 1)
    for low in range(-2, 11):
        for high in range(low, 11):
            var remove = Interval[Int](low, high)
            var b = box(low, -1, high, 2)
            var remaining = a.difference(b)
            for x in range(-3, 12):
                assert_equal(
                    remaining.contains_cell(x, 0),
                    x in base and not (x in remove),
                )
    assert_true(a.difference(box(0, 1, 8, 3)) == a)
    assert_true(a.difference(box(8, 0, 10, 1)) == a)
    assert_false(a.is_subset(box(1, 0, 9, 1)))


def test_partition_laws_and_sections() raises:
    for s in range(128):
        var (a, b) = pair(s)
        var left = a.difference(b)
        var right = b.difference(a)
        var both = a.intersection(b)
        assert_equal(left.area() + both.area(), a.area())
        assert_true(a == left.union(both))
        assert_true(b == right.union(both))
        assert_false(left.intersects(b))
        assert_true(both.is_subset(b))
        assert_true(both.is_subset(a))
        assert_true(a.is_subset(a.union(b)))
        assert_equal(a.is_subset(b), left.is_empty())
        for x in range(-10, 16):
            var expected = a.section(x).difference(b.section(x))
            check_section(left, x, expected)


def test_large_box_and_fragmentation() raises:
    var m = 1000000000
    var a = box(-m, -m, m, m)
    var parts = List[IntRect]()
    for k in range(129):
        parts.append(IntRect(-m, -200 + 3 * k, m, -199 + 3 * k))
    var b = OrthogonalPolygonSet.from_rectangles(parts)
    var c = a.difference(b)
    assert_equal(c.area(), 4000000000000000000 - 129 * 2 * m)
    assert_equal(len(c.rectangles()), 130)
    assert_true(c.union(b) == a)
    assert_equal(b.difference_area(a), 0)
    assert_true(b.is_subset(a))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
