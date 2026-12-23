from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import IntRect, rectangle_union_area
from std.collections import Set


def test_area() raises:
    var a = List[IntRect]()
    var cells = Set[Int]()
    for i in range(150):
        var x = i * 7 % 13 - 6
        var y = i * 19 % 11 - 5
        var r = IntRect(x, y, x + i % 5, y + i % 7)
        a.append(r.copy())
        for u in range(x, r.right):
            for v in range(y, r.top):
                cells.add(100 * u + v)
        assert_equal(rectangle_union_area(a), len(cells))
    var b = IntRect(0, 0, 5, 5)
    for x in range(7):
        var c = IntRect(x, x, x + 3, x + 3)
        var overlap = max(0, min(3, 5 - x))
        assert_equal(
            rectangle_union_area([b.copy(), c.copy(), b.copy()]),
            34 - overlap * overlap,
        )
    var m = 1000000000
    assert_equal(rectangle_union_area([IntRect(-m, -m, m, m)]), 4 * m * m)
    with assert_raises():
        _ = rectangle_union_area([IntRect(Int.min, 0, Int.max, 2)])
    with assert_raises():
        _ = rectangle_union_area([IntRect(1, 1, 0, 2)])
    assert_equal(rectangle_union_area([]), 0)


def test_coincident_events() raises:
    var m = 1000000000
    var rectangles = List[IntRect]()
    for i in range(101):
        var x = i * 2 * m // 101 - m
        var y = (i + 1) * 2 * m // 101 - m
        rectangles.append(IntRect(x, -m, y, 0))
        rectangles.append(IntRect(x, -m, y, 0))
        rectangles.append(IntRect(x, 0, y, m))
        rectangles.append(IntRect(x, -m, x, m))
    assert_equal(rectangle_union_area(rectangles), 4 * m * m)
    rectangles.append(IntRect(-m, -m, m, m))
    assert_equal(rectangle_union_area(rectangles), 4 * m * m)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
