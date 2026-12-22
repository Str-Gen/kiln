from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import (
    IntPoint,
    convex_hull,
    ring_simplicity,
    ring_convexity,
)

comptime P = IntPoint


def _check(path: List[P]) raises:
    var n = len(path)
    var result = ring_convexity(path)
    var support = True
    var sign = 0
    var corners = List[P]()
    for i in range(n):
        ref a = path[i]
        ref b = path[(i + 1) % n]
        # Compare the dot product with a normal to the edge.
        var nx = a.y - b.y
        var ny = b.x - a.x
        var base = nx * a.x + ny * a.y
        var prev = path[(i + n - 1) % n].copy()
        if nx * prev.x + ny * prev.y != base:
            corners.append(a.copy())
        for p in path:
            var value = nx * p.x + ny * p.y
            if value != base:
                var s = 1 if value > base else -1
                if sign and s != sign:
                    support = False
                sign = s
    var hull = convex_hull(path)
    assert_equal(result.convex, support)
    assert_equal(result.strict, support and len(hull) == n)
    # The lexicographically least vertex of a simple ring is extreme.
    var first = 0
    for i in range(n):
        if path[i].x == hull[0].x and path[i].y == hull[0].y:
            first = i
    ref p = path[(first + n - 1) % n]
    ref q = hull[0]
    ref r = path[(first + 1) % n]
    var ccw = (p.x - q.x) * (r.y - q.y) < (p.y - q.y) * (r.x - q.x)
    assert_equal(result.counterclockwise, ccw)
    if support:
        if not ccw:
            corners.reverse()
        assert_equal(len(corners), len(hull))
        for i in range(len(corners)):
            if corners[i].x == q.x and corners[i].y == q.y:
                for j in range(len(hull)):
                    ref got = corners[(i + j) % len(corners)]
                    assert_equal(got.x, hull[j].x)
                    assert_equal(got.y, hull[j].y)
                break
    var closed = path.copy()
    closed.append(path[0].copy())
    var same = ring_convexity(closed)
    assert_equal(same.convex, result.convex)
    assert_equal(same.strict, result.strict)
    assert_equal(same.counterclockwise, result.counterclockwise)


def test_all_simple_grid_rings() raises:
    var words = 9 * 9 * 9
    for n in range(3, 7):
        for code in range(words):
            var x = code
            var points = List[P](capacity=n)
            for _ in range(n):
                points.append(P(x % 3, x // 3 % 3))
                x //= 9
            if (
                points[0].x == points[n - 1].x
                and points[0].y == points[n - 1].y
            ):
                continue
            if ring_simplicity(points).simple:
                _check(points)
        words *= 9


def test_extremes_and_skinny_turns() raises:
    var b = 1000000000
    var path: List[P] = [P(-b, -b), P(b, -b), P(b, b), P(-b, b)]
    _check(path)
    path.reverse()
    _check(path)
    _check([P(0, 0), P(b, b - 1), P(b - 1, b - 2)])
    var flat = List[P]()
    for i in range(65537):
        flat.append(P(i, 0))
    flat.append(P(0, 1))
    var result = ring_convexity(flat)
    assert_true(result.convex and not result.strict and result.counterclockwise)


def test_local_failures() raises:
    var bad: List[List[P]] = [
        [],
        [P(1, 1)],
        [P(1, 1), P(0, 0), P(1, 1)],
        [P(0, 0), P(1, 1), P(2, 2)],
        [P(0, 0), P(1, 1), P(0, 1), P(1, 0)],
        [P(0, 0), P(3, 0), P(2, 0), P(1, 3)],
        [P(0, 0), P(1, 0), P(1, 0), P(0, 1)],
        [P(0, 0), P(1, 0), P(0, 1), P(0, 0), P(0, 0)],
        [P(0, 0), P(1, 0), P(0, Int.min)],
    ]
    for ring in bad:
        with assert_raises():
            _ = ring_convexity(ring)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
