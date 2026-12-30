"""Independent integer cell and section models for orthogonal overlays."""

from std.testing import assert_equal, assert_true
from std.collections.interval import Interval
from datastructures import (
    IntPoint,
    IntRect,
    IntervalSet,
    OrthogonalPolygonSet,
    rectangle_union_area,
    rectangle_perimeter,
)


def ring(x0: Int, y0: Int, x1: Int, y1: Int) -> List[IntPoint]:
    return [
        IntPoint(x0, y0),
        IntPoint(x0, y1),
        IntPoint(x1, y1),
        IntPoint(x1, y0),
    ]


def cells(mask: Int, w: Int = 3, h: Int = 2) -> List[IntRect]:
    var output = List[IntRect]()
    for k in range(w * h):
        if (mask >> k) & 1:
            var x = k % w
            var y = k // w
            output.append(IntRect(x, y, x + 1, y + 1))
    return output^


def occupied(rects: List[IntRect], x: Int, y: Int) -> Bool:
    for r in rects:
        if x in Interval[Int](r.left, r.right) and y in Interval[Int](
            r.bottom, r.top
        ):
            return True
    return False


def section(rects: List[IntRect], x: Int) raises -> IntervalSet[Int]:
    var output = IntervalSet[Int]()
    for r in rects:
        if r.left <= x and x < r.right:
            output.add(r.bottom, r.top)
    return output^


def check_section(
    a: OrthogonalPolygonSet, x: Int, want: IntervalSet[Int]
) raises:
    var actual = a.section(x)
    assert_true(actual.validate())
    var u = actual.ranges()
    var v = want.ranges()
    assert_equal(len(u), len(v))
    for k in range(len(u)):
        assert_equal(u[k].low, v[k].low)
        assert_equal(u[k].high, v[k].high)


def check_grid(
    a: OrthogonalPolygonSet, mask: Int, w: Int = 3, h: Int = 2
) raises:
    var total = 0
    var perimeter = 0

    def at(x: Int, y: Int) {mask, w, h} -> Bool:
        if x < 0 or y < 0 or x >= w or y >= h:
            return False
        return Bool((mask >> (y * w + x)) & 1)

    for x in range(-1, w + 1):
        for y in range(-1, h + 1):
            var inside = at(x, y)
            assert_equal(a.contains_cell(x, y), inside)
            if inside:
                total += 1
                perimeter += (
                    4
                    - Int(at(x - 1, y))
                    - Int(at(x + 1, y))
                    - Int(at(x, y - 1))
                    - Int(at(x, y + 1))
                )
    assert_equal(a.area(), total)
    assert_equal(a.perimeter(), SIMD[.uint128, 1](perimeter))
    assert_equal(a.is_empty(), total == 0)


def check_rectangles(a: OrthogonalPolygonSet, rects: List[IntRect]) raises:
    var tiles = a.rectangles()
    var area = 0
    for i in range(len(tiles)):
        var left = tiles[i].left
        var bottom = tiles[i].bottom
        assert_true(tiles[i].right > left and tiles[i].top > bottom)
        if i:
            var p = tiles[i - 1].copy()
            if p.left == left:
                assert_equal(tiles[i].right, p.right)
                assert_true(p.top < bottom)
            else:
                assert_true(p.right <= left)
        area += (tiles[i].right - left) * (tiles[i].top - bottom)
    assert_equal(area, a.area())
    assert_equal(area, rectangle_union_area(rects))
    assert_equal(a.perimeter(), rectangle_perimeter(rects))
    assert_true(OrthogonalPolygonSet.from_rectangles(tiles) == a)


def pair(s: Int) raises -> Tuple[OrthogonalPolygonSet, OrthogonalPolygonSet]:
    """Deterministic rectangle multiset and alternating concave parity walks."""
    var left = List[IntRect]()
    var right = List[List[IntPoint]]()
    for i in range(37 * s % 23):
        var x = (53 * i + 7 * s) % 17 - 9
        var y = (7 * i + 13 * s) % 19 - 9
        var w = (19 * i + 5 * s) % 8
        var h = (5 * i + 17 * s) % 8
        left.append(IntRect(x, y, x + w, y + h))
    for i in range(13 * s % 17):
        var x = (31 * i + 11 * s) % 17 - 9
        var y = (11 * i + 5 * s) % 19 - 9
        var w = 2 + (17 * i + 7 * s) % 5
        var h = 2 + (7 * i + 3 * s) % 5
        var v: List[IntPoint] = [IntPoint(x, y), IntPoint(x + w, y)]
        if (s + i) % 2:
            v.append(IntPoint(x + w, y + 1))
            v.append(IntPoint(x + 1, y + 1))
            v.append(IntPoint(x + 1, y + h))
        else:
            v.append(IntPoint(x + w, y + h))
        v.append(IntPoint(x, y + h))
        if (i + s) % 3 == 0:
            v.reverse()
        right.append(v^)
    return (
        OrthogonalPolygonSet.from_rectangles(left),
        OrthogonalPolygonSet(right),
    )


def box(
    left: Int, bottom: Int, right: Int, top: Int
) raises -> OrthogonalPolygonSet:
    var rects: List[IntRect] = [IntRect(left, bottom, right, top)]
    return OrthogonalPolygonSet.from_rectangles(rects)
