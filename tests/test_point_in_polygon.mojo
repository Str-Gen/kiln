from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import IntPoint, point_in_polygon, PointLocation


def test_grid() raises:
    var rings: List[List[IntPoint]] = [
        [IntPoint(0, 0), IntPoint(10, 0), IntPoint(10, 10), IntPoint(0, 10)],
        [IntPoint(2, 2), IntPoint(5, 2), IntPoint(5, 5), IntPoint(2, 5)],
    ]
    for x in range(-1, 12):
        for y in range(-1, 12):
            var inside = 0 < x < 10 and 0 < y < 10
            var hole = 2 <= x <= 5 and 2 <= y <= 5
            var edge = (0 <= x <= 10 and 0 <= y <= 10 and not inside) or (
                hole and not (2 < x < 5 and 2 < y < 5)
            )
            var expected = (
                PointLocation.boundary if edge else PointLocation.inside if inside
                and not hole else PointLocation.outside
            )
            assert_equal(point_in_polygon(IntPoint(x, y), rings), expected)
    var tri: List[List[IntPoint]] = [
        [IntPoint(0, 0), IntPoint(10, 0), IntPoint(0, 10)]
    ]
    for x in range(1, 10):
        for y in range(1, 11):
            if x + y == 10:
                continue
            var crossings = 0
            for i in range(3):
                var a = tri[0][i].copy()
                var b = tri[0][(i + 1) % 3].copy()
                if (a.x > x) != (b.x > x):
                    if Float64(a.y) + Float64(
                        (b.y - a.y) * (x - a.x)
                    ) / Float64(b.x - a.x) > Float64(y):
                        crossings += 1
            assert_equal(
                point_in_polygon(IntPoint(x, y), tri) == PointLocation.inside,
                crossings % 2 == 1,
            )
    assert_equal(point_in_polygon(IntPoint(0, 0), []), PointLocation.outside)
    with assert_raises():
        _ = point_in_polygon(IntPoint(0, 0), [[]])


def test_extreme_rings_and_late_error() raises:
    var m = 1000000000
    var shell: List[IntPoint] = [
        IntPoint(-m, -m),
        IntPoint(-m, m),
        IntPoint(m, m),
        IntPoint(m, -m),
        IntPoint(-m, -m),
    ]
    var hole: List[IntPoint] = [
        IntPoint(-m + 2, 0),
        IntPoint(0, -m + 2),
        IntPoint(m - 2, 0),
        IntPoint(0, m - 2),
    ]
    var rings: List[List[IntPoint]] = [shell^, hole^]
    for x in [-m, -m + 1, -m + 2, -1, 0, m - 3, m - 2, m - 1, m]:
        for y in [-m, -m + 1, -1, 0, 1, m - 1, m]:
            var d = abs(x) + abs(y)
            var on = abs(x) == m or abs(y) == m or d == m - 2
            var expected = (
                PointLocation.boundary if on else PointLocation.outside if d
                < m - 2 else PointLocation.inside
            )
            assert_equal(point_in_polygon(IntPoint(x, y), rings), expected)
    rings[1][3].y = Int.max
    with assert_raises():
        _ = point_in_polygon(IntPoint(m, m), rings)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
