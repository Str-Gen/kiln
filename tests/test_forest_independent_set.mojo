from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import forest_independent_set

comptime W = SIMD[DType.int128, 1]


def _check(p: List[Int], w: List[Int]) raises:
    var n = len(p)
    var result = forest_independent_set(p, w)
    var best = W(0)
    for mask in range(1 << n):
        var value = W(0)
        var valid = True
        for i in range(n):
            if (mask >> i) & 1:
                if p[i] >= 0 and (mask >> p[i]) & 1:
                    valid = False
                    break
                value += W(w[i])
        if valid:
            best = max(best, value)
    var before = -1
    var used = List[Bool](length=n, fill=False)
    var sum = W(0)
    for i in result.vertices:
        assert_true(i > before and i < n)
        before = i
        used[i] = True
        sum += W(w[i])
    for i in range(n):
        if used[i] and p[i] >= 0:
            assert_false(used[p[i]])
    assert_equal(result.weight, sum)
    assert_equal(sum, best)


def test_all_ternary_weights_and_forests() raises:
    var count = 1
    for n in range(6):
        if n:
            count *= n * 3
        for code in range(count):
            var x = code
            var p = List[Int]()
            var w = List[Int]()
            for i in range(n):
                p.append(x % (i + 1) - 1)
                x //= i + 1
                w.append(x % 3 - 1)
                x //= 3
            _check(p, w)
    _check([4, 3, -1, 4, 2, 0, -1, 6, 7, 2], [5, 4, 0, 1, -1, 0, 0, 1, 1, 2])


def test_signed_limits_and_ties() raises:
    _check([-1, 0, 1, 1, 0], [Int.min, Int.max, Int.max, Int.max, 1])
    var none = forest_independent_set([-1, 0, 1], [0, Int.min, -2])
    assert_equal(len(none.vertices), 0)
    var tie = forest_independent_set([-1, 0, 0], [10, 4, 6])
    var expected: List[Int] = [1, 2]
    assert_equal(tie.vertices, expected)


def test_long_path_and_errors() raises:
    var n = 65537
    var p = List[Int](length=n, fill_with=lambda i: i - 1)
    var a = List[Int](length=n, fill=Int.max)
    var result = forest_independent_set(p, a)
    p.clear()
    a.clear()
    assert_equal(result.weight, W(32769) * W(Int.max))
    assert_equal(len(result.vertices), 32769)
    for i in range(32769):
        assert_equal(result.vertices[i], 2 * i)
    with assert_raises():
        _ = forest_independent_set([0], [5])
    with assert_raises():
        _ = forest_independent_set([-1], [])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
