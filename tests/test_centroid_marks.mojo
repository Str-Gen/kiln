from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import CentroidMarks


def _check(t: CentroidMarks, p: List[Int], on: List[Bool]) raises:
    var n = len(p)
    var owner = List[Int](length=n, fill=-1)
    var dist = List[Int](length=n, fill=-1)
    var q = List[Int]()
    for i in range(n):
        assert_equal(t.marked(i), on[i])
        if on[i]:
            owner[i] = i
            dist[i] = 0
            q.append(i)
    var h = 0
    while h < len(q):
        var u = q[h]
        h += 1
        for v in range(n):
            if dist[v] < 0 and (p[v] == u or p[u] == v):
                dist[v] = dist[u] + 1
                owner[v] = owner[u]
                q.append(v)
    for i in range(n):
        var result = t.nearest(i)
        assert_equal(Bool(result), owner[i] >= 0)
        if owner[i] >= 0:
            assert_equal(result.value().vertex, owner[i])
            assert_equal(result.value().distance, dist[i])


def _depth(t: CentroidMarks) raises:
    for v in range(len(t)):
        var chain = t.levels(v)
        assert_true(chain > 0)
        assert_true((1 << (chain - 1)) <= len(t))
        assert_true(chain <= t.height())
        assert_equal(t._paths[v][chain - 1].center, v)
        assert_equal(t._paths[v][chain - 1].distance, 0)


def test_all_markings_gray_order_and_copy() raises:
    var p: List[Int] = [4, 3, -1, 4, 2, 0, -1, 6, 7, 2]
    var t = CentroidMarks(p)
    _depth(t)
    var on = List[Bool](length=len(p), fill=False)
    _check(t, p, on)
    for i in range(1, 1 << len(p)):
        var x = i
        var v = 0
        while not (x & 1):
            v += 1
            x >>= 1
        on[v] = not on[v]
        assert_equal(t.toggle(v), on[v])
        _check(t, p, on)
    var other = t.copy()
    _ = other.toggle(3)
    _check(t, p, on)
    p.clear()
    _check(
        other,
        [4, 3, -1, 4, 2, 0, -1, 6, 7, 2],
        [False, False, False, True, False, False, False, False, False, True],
    )


def test_random_toggles_and_multisource_bfs() raises:
    var n = 89
    var p = List[Int](length=n, fill_with=lambda i: (i - 1) // 2)
    p[6] = -1
    var t = CentroidMarks(p)
    _depth(t)
    var on = List[Bool](length=n, fill=False)
    var s = UInt64(10301)
    for _ in range(2048):
        s = s * 6364136223846793005 + 1442695040888963407
        var v = Int(s >> 32) % n
        on[v] = not on[v]
        assert_equal(t.toggle(v), on[v])
        _check(t, p, on)


def test_large_path_and_star() raises:
    var n = 16385
    var p = List[Int](length=n, fill_with=lambda i: i - 1)
    var t = CentroidMarks(p)
    _depth(t)
    _ = t.toggle(n - 1)
    _ = t.toggle(0)
    assert_equal(t.nearest(n // 2).value().vertex, 0)
    assert_equal(t.nearest(n // 2).value().distance, n // 2)
    _ = t.toggle(0)
    assert_equal(t.nearest(0).value().distance, n - 1)
    for i in range(1, n):
        p[i] = 0
    var star = CentroidMarks(p)
    assert_equal(star.height(), 2)
    for i in range(n - 1, 0, -1):
        _ = star.toggle(i)
        assert_equal(star.nearest(0).value().vertex, i)
    for i in range(1, n):
        _ = star.toggle(i)
    assert_false(Bool(star.nearest(0)))


def test_empty_and_invalid() raises:
    var e = CentroidMarks([])
    assert_equal(e.height(), 0)
    with assert_raises():
        _ = e.toggle(0)
    with assert_raises():
        _ = CentroidMarks([0])
    var t = CentroidMarks([-1, -1])
    for v in [Int.min, -1, 2, Int.max]:
        with assert_raises():
            _ = t.toggle(v)
        with assert_raises():
            _ = t.nearest(v)
        with assert_raises():
            _ = t.marked(v)
        with assert_raises():
            _ = t.levels(v)
    assert_false(Bool(t.nearest(0)))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
