from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import LazyPathSums

comptime W = SIMD[DType.int128, 1]


def _path(p: List[Int], a: Int, b: Int) -> List[Int]:
    var left = List[Int]()
    var right = List[Int]()
    var u = a
    var v = b
    while u >= 0:
        left.append(u)
        u = p[u]
    while v >= 0:
        right.append(v)
        v = p[v]
    var common = -1
    while (
        len(left)
        and len(right)
        and left[len(left) - 1] == right[len(right) - 1]
    ):
        common = left.pop()
        _ = right.pop()
    if common < 0:
        return List[Int]()
    left.append(common)
    while len(right):
        left.append(right.pop())
    return left^


def test_paths_and_atomic_failures() raises:
    var n = 129
    var p = List[Int](length=n, fill_with=lambda i: (i - 1) // 2)
    p[5] = -1
    p[37] = -1
    var values = List[Int](length=n, fill_with=lambda i: i - 64)
    var tree = LazyPathSums(p, values)
    var s = UInt64(9901)
    for step in range(8192):
        s = s * 6364136223846793005 + 1442695040888963407
        var a = Int(s >> 32) % n
        var b = Int(s >> 16) % n
        var path = _path(p, a, b)
        var x = Int(s % 51) - 25
        if not len(path):
            with assert_raises():
                tree.add(a, b, x)
            with assert_raises():
                _ = tree.query(b, a)
        else:
            if step % 3:
                tree.add(a, b, x)
                for v in path:
                    values[v] += x
            var total = 0
            for v in path:
                total += values[v]
            assert_equal(tree.query(b, a), W(total))
        if step % 23 == 0:
            for i in range(n):
                assert_equal(tree.get(i), W(values[i]))
    for i in range(n):
        assert_equal(tree.get(i), W(values[i]))


def test_shapes_against_walks() raises:
    var s = UInt64(515)
    for shape in range(5):
        for n in [1, 2, 3, 64, 65, 600]:
            var p = List[Int](length=n, fill=-1)
            for v in range(1, n):
                s = s * 6364136223846793005 + 1442695040888963407
                var r = Int(s >> 33)
                if shape == 0:
                    p[v] = v - 1
                elif shape == 1:
                    p[v] = v - 1 if v <= n // 2 else r % (n // 2 + 1)
                elif shape == 2:
                    p[v] = v - 2 if v % 2 == 0 else v - 1
                elif shape == 3:
                    p[v] = r % v
                elif r % 41:
                    p[v] = max(0, v - 1 - r % 4)
            var values = List[Int](length=n, fill_with=lambda i: 3 * i - n)
            var tree = LazyPathSums(p, values)
            for step in range(300):
                s = s * 6364136223846793005 + 1442695040888963407
                var a = Int(s >> 34) % n
                var b = Int(s >> 13) % n
                var path = _path(p, a, b)
                if not len(path):
                    continue
                if step % 2:
                    var x = Int(s % 2001) - 1000
                    tree.add(a, b, x)
                    for v in path:
                        values[v] += x
                var total = 0
                for v in path:
                    total += values[v]
                assert_equal(tree.query(a, b), W(total))
                assert_equal(tree.get(b), W(values[b]))
            for v in range(n):
                assert_equal(tree.get(v), W(values[v]))


def test_extreme_updates_and_snapshot() raises:
    var n = 65537
    var t = LazyPathSums(
        List[Int](length=n, fill_with=lambda i: i - 1),
        List[Int](length=n, fill=Int.min),
    )
    assert_equal(len(t), n)
    t.add(n - 1, 0, Int.min)
    var other = t.copy()
    t.add(1, n - 1, Int.max)
    assert_equal(other.query(0, n - 1), W(n) * W(Int.min) * 2)
    assert_equal(t.query(n - 1, 0), W(n + 1) * W(Int.min) - W(n - 1))
    other.add(0, 0, 1)
    assert_equal(other.get(0), W(Int.min) * 2 + 1)
    assert_equal(t.get(0), W(Int.min) * 2)


def test_rejection_before_changes() raises:
    var t = LazyPathSums([-1, 0, -1], [5, 6, 7])
    t.add(0, 1, 1)
    var room = t.remaining_magnitude()
    for v in [Int.min, -1, 2, 3, Int.max]:
        with assert_raises():
            t.add(v, 1, 99)
        with assert_raises():
            t.add(1, v, 99)
        with assert_raises():
            _ = t.query(0, v)
        assert_equal(t.remaining_magnitude(), room)
    t._room = 3
    with assert_raises():
        t.add(0, 1, Int.min)
    t.add(0, 1, -3)
    t.add(1, 1, 0)
    with assert_raises():
        t.add(0, 0, 1)
    assert_equal(t.query(0, 1), W(7))
    assert_equal(t.get(2), W(7))
    with assert_raises():
        _ = LazyPathSums([0], [1])
    with assert_raises():
        _ = LazyPathSums([-1], [])
    var empty = LazyPathSums([], [])
    with assert_raises():
        empty.add(0, 0, 0)
    with assert_raises():
        _ = empty.get(-1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
