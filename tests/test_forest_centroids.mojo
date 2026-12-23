from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import forest_centroids


def _check(p: List[Int]) raises:
    var n = len(p)
    var expected = List[Int]()
    for cut in range(n):
        var seen = List[Bool](length=n, fill=False)
        seen[cut] = True
        var size = 1
        var largest = 0
        for start in range(n):
            if seen[start] or not (p[start] == cut or p[cut] == start):
                continue
            var q: List[Int] = [start]
            seen[start] = True
            var h = 0
            while h < len(q):
                var u = q[h]
                h += 1
                for v in range(n):
                    if not seen[v] and (p[u] == v or p[v] == u):
                        seen[v] = True
                        q.append(v)
            size += len(q)
            largest = max(largest, len(q))
        if largest <= size // 2:
            expected.append(cut)
    assert_equal(forest_centroids(p), expected)


def test_recount_all_small_forests() raises:
    _check([4, 3, -1, 4, 2, 0, -1, 6, 7, 2])
    var count = 1
    for n in range(8):
        count *= max(1, n)
        for code in range(count):
            var p = List[Int]()
            var x = code
            for i in range(n):
                p.append(x % (i + 1) - 1)
                x //= i + 1
            _check(p)


def test_path_star_isolates_and_ties() raises:
    var n = 65536
    var p = List[Int](length=n, fill_with=lambda i: i - 1)
    var expected: List[Int] = [32767, 32768]
    assert_equal(forest_centroids(p), expected)
    for i in range(n):
        p[i] = n - 1
    p[n - 1] = -1
    expected = [n - 1]
    assert_equal(forest_centroids(p), expected)
    assert_equal(len(forest_centroids(List[Int](length=n, fill=-1))), n)
    expected = [0, 1, 2, 3, 4]
    assert_equal(forest_centroids([1, -1, 3, -1, -1]), expected)


def test_invalid() raises:
    with assert_raises():
        _ = forest_centroids([0])
    with assert_raises():
        _ = forest_centroids([2, -1])
    with assert_raises():
        _ = forest_centroids([-1, 2, 1])
    with assert_raises():
        _ = forest_centroids([-2])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
