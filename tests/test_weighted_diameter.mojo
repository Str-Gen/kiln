from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import weighted_diameter

comptime W = SIMD[DType.int128, 1]


def _check(p: List[Int], w: List[Int]) raises:
    var n = len(p)
    var path = weighted_diameter(p, w)
    if n == 0:
        assert_false(Bool(path))
        return
    var best = W(0)
    var first = 0
    var second = 0
    for i in range(n):
        var seen = List[Bool](length=n, fill=False)
        var dist = List[W](length=n, fill=0)
        var a = i
        while a >= 0:
            seen[a] = True
            if p[a] >= 0:
                dist[p[a]] = dist[a] + W(w[a])
            a = p[a]
        for j in range(i, n):
            var b = j
            var cost = W(0)
            while b >= 0 and not seen[b]:
                cost += W(w[b])
                b = p[b]
            if b >= 0:
                cost += dist[b]
                if cost > best:
                    best = cost
                    first = i
                    second = j
    assert_true(Bool(path))
    assert_equal(path.value().weight, best)
    assert_equal(path.value().first, first)
    assert_equal(path.value().second, second)


def test_all_signed_increasing_forests() raises:
    # Each nonroot chooses an earlier vertex and an edge from {-1,0,1}.
    var count = 1
    for n in range(7):
        count *= max(1, 1 + 3 * (n - 1))
        for code in range(count):
            var x = code
            var p = List[Int]()
            var w = List[Int]()
            for i in range(n):
                var y = x % (3 * i + 1)
                x //= 3 * i + 1
                p.append(-1 if not y else (y - 1) // 3)
                w.append(0 if not y else (y - 1) % 3 - 1)
            _check(p, w)


def test_signs_extremes_ties_and_relabelling() raises:
    _check([4, 3, -1, 4, 2, 0, -1, 6, 7, 2], [5, 4, 0, 1, -1, 0, 0, 1, 1, 2])
    _check([-1, 0, 1, 1, 0], [0, Int.min, Int.max, Int.max, 1])
    _check([3, 3, 3, -1], [0, 0, 0, 0])
    _check([3, 3, 3, -1], [Int.min, -1, -8, 0])
    _check([4, 4, 4, 4, -1], [7, 7, 7, 7, 0])


def test_path_and_bad_input() raises:
    var n = 65537
    var p = List[Int](length=n, fill_with=lambda i: i - 1)
    var w = List[Int](length=n, fill=Int.max)
    w[0] = 0
    var path = weighted_diameter(p, w).value().copy()
    assert_equal(path.weight, W(n - 1) * W(Int.max))
    assert_equal(path.first, 0)
    assert_equal(path.second, n - 1)
    with assert_raises():
        _ = weighted_diameter([-1], [1])
    with assert_raises():
        _ = weighted_diameter([-1], [])
    with assert_raises():
        _ = weighted_diameter([1, 0], [1, 1])
    with assert_raises():
        _ = weighted_diameter([1], [0])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
