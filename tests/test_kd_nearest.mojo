from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import KDTree, IntPoint, kd_nearest


def _check(t: KDTree, p: List[IntPoint], q: IntPoint, k: Int) raises:
    var d = List[Int]()
    var order = List[Int]()
    for i in range(len(p)):
        var dx = p[i].x - q.x
        var dy = p[i].y - q.y
        d.append(dx * dx + dy * dy)
        order.append(i)
    sort[stable=True](order, lambda a, b: d[a] < d[b])
    var r = kd_nearest(t, q, k)
    assert_equal(len(r.neighbors), min(k, len(p)))
    assert_true(r.visited <= len(p) and r.visited >= len(r.neighbors))
    assert_true(r.peak_pending <= len(p))
    for i in range(len(r.neighbors)):
        assert_equal(r.neighbors[i].id, order[i])
        assert_equal(r.neighbors[i].squared_distance, d[order[i]])


def test_sorted_reference() raises:
    var s = UInt64(12601)
    for n in range(129):
        var p = List[IntPoint]()
        for _ in range(n):
            s = s * 6364136223846793005 + 1442695040888963407
            p.append(IntPoint(Int(s % 19) - 9, Int((s >> 17) % 31) - 15))
        var t = KDTree(p)
        for x in range(-12, 13, 3):
            for k in [0, 1, 3, n // 2, n, n + 1, Int.max]:
                _check(t, p, IntPoint(x, 1 - x), k)


def test_all_equal_and_symmetric_ties() raises:
    var t = KDTree(List[IntPoint](length=4097, fill=IntPoint(2, 2)))
    var r = kd_nearest(t, IntPoint(2, 2), 3)
    assert_equal(r.visited, 4097)
    for i in range(3):
        assert_equal(r.neighbors[i].id, i)
    var p: List[IntPoint] = [
        IntPoint(0, 1),
        IntPoint(1, 0),
        IntPoint(-1, 0),
        IntPoint(0, -1),
    ]
    for k in range(6):
        _check(KDTree(p), p, IntPoint(0, 0), k)


def test_extremes_and_rejections() raises:
    var b = 1000000000
    var p: List[IntPoint] = [IntPoint(-b, b), IntPoint(b, b), IntPoint(-b, -b)]
    var t = KDTree(p)
    _check(t, p, IntPoint(b, -b), 3)
    with assert_raises():
        _ = kd_nearest(t, IntPoint(0, 0), -1)
    with assert_raises():
        _ = kd_nearest(KDTree([]), IntPoint(0, Int.max), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
