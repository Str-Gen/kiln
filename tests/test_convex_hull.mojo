from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import IntPoint, convex_hull


def test_support() raises:
    for mask in range(512):
        var p = List[IntPoint]()
        for i in range(9):
            if mask & (1 << i):
                p.append(IntPoint(i % 3, i // 3))
        var h = convex_hull(p)
        if len(p) < 2:
            assert_equal(len(h), len(p))
            continue
        var count = 0
        for a in p:
            for b in p:
                var dx = b.x - a.x
                var dy = b.y - a.y
                if dx == 0 and dy == 0:
                    continue
                var support = True
                for c in p:
                    var side = dx * (c.y - a.y) - dy * (c.x - a.x)
                    var proj = dx * (c.x - a.x) + dy * (c.y - a.y)
                    if side < 0 or (
                        side == 0 and (proj < 0 or proj > dx * dx + dy * dy)
                    ):
                        support = False
                if support:
                    count += 1
                    var found = False
                    for j in range(len(h)):
                        var k = (j + 1) % len(h)
                        if (
                            h[j].x == a.x
                            and h[j].y == a.y
                            and h[k].x == b.x
                            and h[k].y == b.y
                        ):
                            found = True
                    assert_true(found)
        assert_equal(len(h), count)
    assert_equal(len(convex_hull([IntPoint(0, 0), IntPoint(0, 0)])), 1)
    with assert_raises():
        _ = convex_hull([IntPoint(1000000001, 0)])


def test_extreme_duplicates_and_collinearity() raises:
    var m = 1000000000
    var a: List[IntPoint] = [
        IntPoint(-m, -m),
        IntPoint(m, -m),
        IntPoint(m, m),
        IntPoint(-m, m),
    ]
    var input = List[IntPoint]()
    for i in range(129):
        input.append(a[(3 * i + 2) % 4].copy())
        input.append(IntPoint(m - i, m))
        input.append(IntPoint(-m, m - i))
        input.append(IntPoint(i - 64, 64 - i))
    var h = convex_hull(input)
    assert_equal(len(h), 4)
    for i in range(4):
        assert_equal(h[i].x, a[i].x)
        assert_equal(h[i].y, a[i].y)
    var straight: List[IntPoint] = [
        IntPoint(m, -m),
        IntPoint(0, 0),
        IntPoint(-m, m),
        IntPoint(-m, m),
    ]
    var ends = convex_hull(straight)
    assert_equal(len(ends), 2)
    assert_equal(ends[0].x, -m)
    assert_equal(ends[1].y, -m)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
