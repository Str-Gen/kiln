"""Orthogonal symmetric difference, area identities and cancellation."""

from std.testing import TestSuite, assert_equal, assert_true
from std.collections.interval import Interval
from datastructures import (
    IntPoint,
    IntRect,
    PointLocation,
    OrthogonalPolygonSet,
)
from overlay_model import box, ring, cells, pair, check_section, check_grid


def test_all_cell_masks() raises:
    var sets = List[OrthogonalPolygonSet]()
    for m in range(64):
        sets.append(OrthogonalPolygonSet.from_rectangles(cells(m)))
    for i in range(64):
        for j in range(64):
            var c = sets[i].symmetric_difference(sets[j])
            assert_true(c == sets[i ^ j])
            assert_equal(sets[i].symmetric_difference_area(sets[j]), c.area())
            check_grid(c, i ^ j)


def test_parity_and_involution() raises:
    var rings: List[List[IntPoint]] = []
    var a = OrthogonalPolygonSet()
    for i in range(48):
        var x = (7 * i) % 23 - 11
        var y = (13 * i) % 17 - 8
        var t = box(x, y, x + 7, y + 6)
        var old = a.copy()
        a = a.symmetric_difference(t)
        rings.append(ring(x, y, x + 7, y + 6))
        assert_true(a == OrthogonalPolygonSet(rings))
        assert_true(a.symmetric_difference(t) == old)
    assert_true(a.symmetric_difference(a).is_empty())
    assert_true(a.symmetric_difference(OrthogonalPolygonSet()) == a)


def test_tied_boundaries_and_sections() raises:
    var a = Interval[Int](0, 8)
    for i in range(-10, 11):
        var b = Interval[Int](i, i + 7)
        var left = box(-3, 0, 3, 8)
        var right = box(-3, i, 3, i + 7)
        var d = left.symmetric_difference(right)
        for y in range(-11, 19):
            assert_equal(d.contains_cell(0, y), (y in a) != (y in b))
    for s in range(128):
        var (x, y) = pair(s)
        var c = x.symmetric_difference(y)
        var both = x.intersection(y)
        assert_equal(c.area() + 2 * both.area(), x.area() + y.area())
        assert_true(c == y.symmetric_difference(x))
        assert_true(c == x.difference(y).union(y.difference(x)))
        assert_true(c == x.union(y).difference(both))
        assert_equal(c.area(), x.symmetric_difference_area(y))
        for k in range(-10, 16):
            var want = x.section(k).symmetric_difference(y.section(k))
            check_section(c, k, want)


def test_extreme_box_and_hole() raises:
    var m = 1000000000
    var a = box(-m, -m, m, m)
    var b = box(-m + 1, -m + 1, m - 1, m - 1)
    assert_equal(a.symmetric_difference_area(a), 0)
    var border = a.symmetric_difference(b)
    assert_equal(a.symmetric_difference_area(b), 7999999996)
    assert_equal(border.area(), 7999999996)
    assert_equal(border.perimeter(), SIMD[.uint128, 1](15999999992))
    assert_true(border.symmetric_difference(b) == a)
    assert_equal(border.locate(IntPoint(0, 0)), PointLocation.outside)


def test_checkerboard_corner_contacts() raises:
    var rows = List[IntRect]()
    var cols = List[IntRect]()
    for k in range(33):
        rows.append(IntRect(0, 2 * k, 66, 2 * k + 1))
        cols.append(IntRect(2 * k, 0, 2 * k + 1, 66))
    var a = OrthogonalPolygonSet.from_rectangles(rows)
    var b = OrthogonalPolygonSet.from_rectangles(cols)
    var c = a.symmetric_difference(b)
    assert_equal(c.area(), 66 * 33)
    assert_equal(c.perimeter(), SIMD[.uint128, 1](4 * 66 * 33))
    for x in range(66):
        for y in range(66):
            assert_equal(c.contains_cell(x, y), Bool((x + y) & 1))
            if x and y:
                assert_equal(c.locate(IntPoint(x, y)), PointLocation.boundary)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
