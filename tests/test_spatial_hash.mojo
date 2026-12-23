from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import SpatialHash, IntPoint


def _check(g: SpatialHash, p: List[IntPoint], q: IntPoint, r: Int) raises:
    var expected = List[Int]()
    for i in range(len(p)):
        var dx = p[i].x - q.x
        var dy = p[i].y - q.y
        if r >= 3000000000 or dx * dx + dy * dy <= r * r:
            expected.append(i)
    var result = g.within(q, r)
    assert_true(result.tested <= len(g) and result.tested >= len(expected))
    sort(result.ids)
    assert_equal(result.ids, expected)


def test_moves_and_scans() raises:
    var s = UInt64(12701)
    for width in [1, 2, 7, 31, Int.max]:
        var p = List[IntPoint](length=127, fill=IntPoint(0, 0))
        var g = SpatialHash(p, width)
        for t in range(2048):
            s = s * 6364136223846793005 + 1442695040888963407
            var id = Int((s >> 17) % 127)
            var x = Int(s % 101) - 50
            var y = Int((s >> 26) % 101) - 50
            p[id] = IntPoint(x, y)
            g.move_point(id, p[id])
            _check(g, p, IntPoint(x, y), 0)
            _check(g, p, IntPoint(-y, x), t % 20)
            assert_equal(g.point(id).x, x)
            assert_equal(g.point(id).y, y)
            assert_true(g.cell_count() <= len(g))


def test_boundary_cells_and_links() raises:
    var p = List[IntPoint]()
    for x in range(-10, 11):
        for y in range(-10, 11):
            p.append(IntPoint(x, y))
    var g = SpatialHash(p, 5)
    assert_equal(g.cell_count(), 25)
    for x in range(-11, 12):
        for y in range(-11, 12):
            _check(g, p, IntPoint(x, y), 5)
    var copy = g.copy()
    for i in range(len(p)):
        g.move_point(i, IntPoint(-10, 0))
    assert_equal(g.cell_count(), 1)
    assert_equal(len(g.within(IntPoint(-10, 0), 0).ids), len(p))
    _check(copy, p, IntPoint(-5, 5), 6)


def test_extremes_invalid_and_empty() raises:
    var b = 1000000000
    var p: List[IntPoint] = [IntPoint(-b, -b), IntPoint(b, b), IntPoint(0, 0)]
    var g = SpatialHash(p, 1)
    for r in [0, b, 2 * b, 2828427124, 2828427125, Int.max]:
        _check(g, p, p[0], r)
    with assert_raises():
        _ = SpatialHash([], 0)
    with assert_raises():
        _ = SpatialHash([IntPoint(0, Int.min)], 1)
    with assert_raises():
        g.move_point(2, IntPoint(b + 1, 0))
    with assert_raises():
        g.move_point(3, IntPoint(0, 0))
    with assert_raises():
        _ = g.within(IntPoint(0, 0), -1)
    with assert_raises():
        _ = g.within(IntPoint(0, Int.min), 1)
    _check(g, p, IntPoint(0, 0), 0)
    _check(SpatialHash([], 1), [], IntPoint(0, 0), Int.max)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
