from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import RerootedSums

comptime W = SIMD[DType.int128, 1]


def _check(p: List[Int]) raises:
    var n = len(p)
    var a = List[Int](length=n, fill_with=lambda i: 1 << i)
    var index = RerootedSums(p, a)
    assert_equal(len(index), n)
    for r in range(n):
        var reroot = List[Int](length=n, fill=-2)
        var q: List[Int] = [r]
        reroot[r] = -1
        var h = 0
        while h < len(q):
            var u = q[h]
            h += 1
            for v in range(n):
                if reroot[v] == -2 and (p[v] == u or p[u] == v):
                    reroot[v] = u
                    q.append(v)
        var expected = List[Int](length=n, fill=0)
        for v in q:
            var u = v
            while u >= 0:
                expected[u] += a[v]
                u = reroot[u]
        for u in range(n):
            if reroot[u] == -2:
                with assert_raises():
                    _ = index.query(u, r)
            else:
                assert_equal(index.query(u, r), W(expected[u]))


def test_every_small_forest_and_root() raises:
    _check([4, 3, -1, 4, 2, 0, -1, 6, 7, 2])
    var count = 1
    for n in range(7):
        count *= max(1, n)
        for code in range(count):
            var p = List[Int]()
            var x = code
            for i in range(n):
                p.append(x % (i + 1) - 1)
                x //= i + 1
            _check(p)


def test_signed_limits_and_independent_copy() raises:
    var p: List[Int] = [-1, 0, 1, 1, 0]
    var a: List[Int] = [Int.min, Int.min, Int.max, Int.max, Int.min]
    var tree = RerootedSums(p, a)
    p.clear()
    a.clear()
    var b = tree.copy()
    _ = tree^
    assert_equal(b.query(1, 0), W(Int.max) - 1)
    assert_equal(b.query(0, 1), 2 * W(Int.min))
    assert_equal(b.query(1, 1), W(Int.min) - 2)
    assert_equal(b.query(1, 3), 2 * W(Int.min) - 1)


def test_balanced_and_path() raises:
    var n = 65537
    var a = List[Int](length=n, fill=1)
    var tree = RerootedSums(List[Int](length=n, fill_with=lambda i: i - 1), a)
    for i in range(n):
        assert_equal(tree.query(i, n - 1), W(i + 1))
    var heap = RerootedSums(
        List[Int](length=n, fill_with=lambda i: (i - 1) // 2), a
    )
    assert_equal(heap.query(0, 65534), W(32770))
    assert_equal(heap.query(0, 65536), W(32768))


def test_invalid() raises:
    with assert_raises():
        _ = RerootedSums([-1], [])
    with assert_raises():
        _ = RerootedSums([1, 0], [1, 1])
    var a = RerootedSums([-1, -1], [1, 2])
    for i in [Int.min, -1, 1, 2, Int.max]:
        with assert_raises():
            _ = a.query(i, 0)
        with assert_raises():
            _ = a.query(0, i)
    var e = RerootedSums([], [])
    with assert_raises():
        _ = e.query(0, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
