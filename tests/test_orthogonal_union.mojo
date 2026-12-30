"""Exact unions, parity rings, canonical pieces and classification."""

from std.testing import (
    TestSuite,
    assert_true,
    assert_false,
    assert_equal,
    assert_raises,
)
from std.collections.interval import Interval
from datastructures import (
    IntPoint,
    IntRect,
    OrthogonalPolygonSet,
    OrthogonalError,
    PointLocation,
    point_in_polygon,
)
from overlay_model import (
    ring,
    cells,
    occupied,
    section,
    check_grid,
    check_rectangles,
    check_section,
)


def test_exhaustive_union() raises:
    var sets = List[OrthogonalPolygonSet]()
    for m in range(64):
        var a = OrthogonalPolygonSet.from_rectangles(cells(m))
        check_grid(a, m)
        sets.append(a^)
    for i in range(64):
        assert_true(sets[i].union(sets[i]) == sets[i])
        for j in range(64):
            var output = sets[i].union(sets[j])
            assert_true(output == sets[i | j])
            check_grid(output, i | j)


def test_holes_islands_and_edges() raises:
    var rings: List[List[IntPoint]] = [
        ring(-5, -5, 5, 5),
        ring(-3, -3, 3, 3),
        ring(-1, -1, 1, 1),
    ]
    var a = OrthogonalPolygonSet(rings)
    assert_equal(a.area(), 68)
    assert_equal(a.perimeter(), SIMD[.uint128, 1](72))
    for x in range(-6, 7):
        for y in range(-6, 7):
            var p = IntPoint(x, y)
            assert_equal(a.locate(p), point_in_polygon(p, rings))
            var d = max(abs(2 * x + 1), abs(2 * y + 1))
            assert_equal(a.contains_cell(x, y), d < 2 or (d > 6 and d < 10))
    rings[1].reverse()
    rings[2].append(rings[2][0].copy())
    assert_true(a == OrthogonalPolygonSet(rings))
    rings.clear()
    assert_true(OrthogonalPolygonSet(rings).is_empty())
    var b = a.copy()
    var rects = b.rectangles()
    assert_equal(len(rects), 9)
    check_rectangles(b, rects)
    rects.clear()
    var spans = a.section(0)
    spans.clear()
    assert_true(a == b)
    assert_equal(b.area(), 68)


def test_concave_closure_and_canceled_edges() raises:
    var elbow: List[IntPoint] = [
        IntPoint(0, 0),
        IntPoint(4, 0),
        IntPoint(4, 1),
        IntPoint(1, 1),
        IntPoint(1, 3),
        IntPoint(0, 3),
    ]
    var rings: List[List[IntPoint]] = [elbow.copy()]
    var a = OrthogonalPolygonSet(rings)
    var blocks: List[IntRect] = [IntRect(0, 0, 4, 1), IntRect(0, 1, 1, 3)]
    assert_true(a == OrthogonalPolygonSet.from_rectangles(blocks))
    rings.append(elbow.copy())
    assert_true(OrthogonalPolygonSet(rings).is_empty())
    rings = [ring(0, 0, 2, 2), ring(2, 0, 4, 2)]
    var together = OrthogonalPolygonSet(rings)
    assert_equal(len(together.rectangles()), 1)
    assert_equal(together.locate(IntPoint(2, 1)), PointLocation.inside)
    rings = [ring(0, 0, 2, 2), ring(2, 2, 4, 4)]
    assert_equal(
        OrthogonalPolygonSet(rings).locate(IntPoint(2, 2)),
        PointLocation.boundary,
    )
    rings = [ring(0, 0, 3, 2), ring(1, 0, 4, 2)]
    assert_equal(OrthogonalPolygonSet(rings).area(), 4)


def test_generated_rectangle_unions() raises:
    for s in range(129):
        var left = List[IntRect]()
        var right = List[IntRect]()
        for k in range((13 * s) % 27):
            var x = ((k * 19 + s * 5) % 17) - 8
            var y = ((k * 7 + s * 11) % 19) - 9
            var r = IntRect(x, y, x + (k + s) % 6, y + (3 * k + s) % 7)
            if k % 3:
                left.append(r^)
            else:
                right.append(r^)
        var a = OrthogonalPolygonSet.from_rectangles(left)
        var b = OrthogonalPolygonSet.from_rectangles(right)
        var output = a.union(b)
        for x in range(-9, 15):
            check_section(output, x, section(left, x).union(section(right, x)))
            for y in range(-10, 16):
                assert_equal(
                    output.contains_cell(x, y),
                    occupied(left, x, y) or occupied(right, x, y),
                )
        left.extend(Span(right))
        check_rectangles(output, left)
        assert_true(output == b.union(a))


def test_stdlib_segment_union() raises:
    for low in range(-5, 5):
        for high in range(low + 1, 7):
            var a = Interval[Int](low, high)
            var b = Interval[Int](-2, 3)
            if a.overlaps(b):
                var u = a.union(b)
                var left: List[IntRect] = [IntRect(4, low, 5, high)]
                var right: List[IntRect] = [IntRect(4, -2, 5, 3)]
                var rects = (
                    OrthogonalPolygonSet.from_rectangles(left)
                    .union(OrthogonalPolygonSet.from_rectangles(right))
                    .rectangles()
                )
                assert_equal(len(rects), 1)
                assert_equal(rects[0].bottom, u.start)
                assert_equal(rects[0].top, u.end)


def test_empty_bounds_and_failures() raises:
    var e = OrthogonalPolygonSet()
    assert_true(e.is_empty())
    assert_false(e.contains_cell(Int.min, Int.max))
    assert_equal(e.locate(IntPoint(Int.min, Int.min)), PointLocation.outside)
    var m = 1000000000
    var extreme: List[List[IntPoint]] = [ring(-m, -m, m, m)]
    var a = OrthogonalPolygonSet(extreme)
    assert_equal(a.area(), 4000000000000000000)
    assert_equal(a.perimeter(), SIMD[.uint128, 1](8000000000))
    assert_true(e.union(a) == a)
    assert_equal(a.locate(IntPoint(m, m)), PointLocation.boundary)
    assert_false(a.contains_cell(m, m))
    var bad: List[List[IntPoint]] = [
        [IntPoint(0, 0), IntPoint(1, 1), IntPoint(1, 0)]
    ]
    with assert_raises(error=OrthogonalError.short_ring):
        _ = OrthogonalPolygonSet(bad)
    bad[0].append(IntPoint(0, 0))
    with assert_raises(error=OrthogonalError.diagonal_edge):
        _ = OrthogonalPolygonSet(bad)
    bad = [ring(-m, 0, Int.max, 2)]
    with assert_raises(error=OrthogonalError.coordinate_out_of_range):
        _ = OrthogonalPolygonSet(bad)
    var r: List[IntRect] = [IntRect(0, 0, 1, 1), IntRect(0, 1, 0, 0)]
    with assert_raises(error=OrthogonalError.reversed_rectangle):
        _ = OrthogonalPolygonSet.from_rectangles(r)
    r[1] = IntRect(Int.min, 0, 0, 0)
    with assert_raises(error=OrthogonalError.coordinate_out_of_range):
        _ = OrthogonalPolygonSet.from_rectangles(r)


def test_touching_walks_retracing_and_redundant_splits() raises:
    # Trace a rectangle, visit its first vertex and trace it again.
    # A nonzero winding fill would keep its interior.
    var repeated = ring(0, 0, 3, 2)
    var copy = repeated.copy()
    repeated.extend(Span(copy))
    var rings: List[List[IntPoint]] = [repeated^]
    assert_true(OrthogonalPolygonSet(rings).is_empty())
    # One walk encloses two lobes joined by a retraced bridge.
    rings[0] = [
        IntPoint(-2, 0),
        IntPoint(-2, 1),
        IntPoint(0, 1),
        IntPoint(0, 0),
        IntPoint(2, 0),
        IntPoint(2, -1),
        IntPoint(4, -1),
        IntPoint(4, 0),
        IntPoint(2, 0),
        IntPoint(0, 0),
    ]
    var two = OrthogonalPolygonSet(rings)
    assert_equal(two.area(), 4)
    assert_equal(two.locate(IntPoint(1, 0)), PointLocation.outside)
    assert_equal(len(two.rectangles()), 2)
    var strips = List[IntRect]()
    for x in range(-256, 256):
        strips.append(IntRect(x, 1, x + 1, 3))
        strips.append(IntRect(x, -1, x + 1, 1))
        strips.append(IntRect(x, 0, x + 1, 3))
    var whole = OrthogonalPolygonSet.from_rectangles(strips)
    assert_equal(len(whole.rectangles()), 1)
    assert_equal(whole.area(), 2048)
    var one: List[List[IntPoint]] = [ring(-256, -1, 256, 3)]
    assert_true(whole == OrthogonalPolygonSet(one))
    assert_true(whole.union(whole) == whole)
    var degenerate: List[List[IntPoint]] = [ring(1, 0, 1, 7)]
    assert_true(OrthogonalPolygonSet(degenerate).is_empty())


def test_events_that_leave_the_section_alone() raises:
    var rows = List[IntRect]()
    for j in range(40):
        rows.append(IntRect(0, 3 * j, 90, 3 * j + 2))
    var plain = OrthogonalPolygonSet.from_rectangles(rows)
    assert_equal(len(plain.rectangles()), 40)
    # Hidden rectangles, abutting pieces and an exchange at one x.
    for x in range(0, 90, 3):
        rows.append(IntRect(x, 0, x + 2, 1))
        rows.append(IntRect(x, 6, x + 3, 8))
    assert_true(OrthogonalPolygonSet.from_rectangles(rows) == plain)
    rows.append(IntRect(-5, 2, 45, 3))
    rows.append(IntRect(45, 5, 95, 6))
    var a = OrthogonalPolygonSet.from_rectangles(rows)
    assert_equal(a.area(), plain.area() + 100)
    for x in range(-6, 97):
        check_section(a, x, section(rows, x))
    check_rectangles(a, rows)
    rows.reverse()
    assert_true(OrthogonalPolygonSet.from_rectangles(rows) == a)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
