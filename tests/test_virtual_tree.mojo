from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import EulerLCA, virtual_tree


def _distance(parents: List[Int], weights: List[Int], a: Int, b: Int) -> Int:
    var cost = List[Int](length=len(parents), fill=-1)
    var d = 0
    var u = a
    while u >= 0:
        cost[u] = d
        d += weights[u]
        u = parents[u]
    var v = b
    d = 0
    while v >= 0:
        if cost[v] >= 0:
            return d + cost[v]
        d += weights[v]
        v = parents[v]
    return -1


def _check(p: List[Int]) raises:
    var index = EulerLCA(p)
    var n = len(p)
    var unit = List[Int](length=n, fill=1)
    for mask in range(1 << n):
        var marked = List[Int]()
        var used = List[Bool](length=n, fill=False)
        var needed = List[Bool](length=n, fill=False)
        for i in range(n - 1, -1, -1):
            if (mask >> i) & 1:
                marked.append(i)
                marked.append(i)
                needed[i] = True
                var u = i
                while u >= 0:
                    used[u] = True
                    u = p[u]
        # Contract unmarked unary prefixes, retain branching points.
        for i in range(n):
            var count = 0
            for j in range(n):
                count += Int(used[j] and p[j] == i)
            needed[i] = needed[i] or count >= 2
        var tree = virtual_tree(index, marked)
        var loc = List[Int](length=n, fill=-1)
        assert_equal(len(tree.parents), len(tree.vertices))
        assert_equal(len(tree.lengths), len(tree.vertices))
        for i in range(len(tree.vertices)):
            var v = tree.vertices[i]
            assert_equal(loc[v], -1)
            loc[v] = i
            var a = p[v]
            while a >= 0 and not needed[a]:
                a = p[a]
            if a < 0:
                assert_equal(tree.parents[i], -1)
                assert_equal(tree.lengths[i], 0)
            else:
                assert_true(loc[a] >= 0)
                assert_equal(tree.parents[i], loc[a])
                assert_equal(tree.lengths[i], _distance(p, unit, v, a))
        for u in range(n):
            assert_equal(loc[u] >= 0, needed[u])
            if needed[u]:
                for v in range(n):
                    if needed[v]:
                        assert_equal(
                            _distance(
                                tree.parents, tree.lengths, loc[u], loc[v]
                            ),
                            _distance(p, unit, u, v),
                        )


def test_all_markings_and_relabelled_forest() raises:
    var count = 1
    for n in range(6):
        count *= max(1, n)
        for code in range(count):
            var p = List[Int]()
            var x = code
            for i in range(n):
                p.append(x % (i + 1) - 1)
                x //= i + 1
            _check(p)
    _check([4, 3, -1, 4, 2, 0, -1, 6, 7, 2])


def test_long_path_duplicates_and_invalid() raises:
    var n = 65537
    var index = EulerLCA(List[Int](length=n, fill_with=lambda i: i - 1))
    var marks = List[Int](length=n, fill=n - 1)
    marks.append(1)
    var result = virtual_tree(index, marks)
    for v in [-1, Int.min, n, Int.max]:
        with assert_raises():
            _ = virtual_tree(index, [0, v])
    marks.clear()
    _ = index^
    var vertices: List[Int] = [1, n - 1]
    var lengths: List[Int] = [0, n - 2]
    assert_equal(result.vertices, vertices)
    assert_equal(result.lengths, lengths)


def test_wide_star() raises:
    var n = 8193
    var p = List[Int](length=n, fill=0)
    p[0] = -1
    var tree = virtual_tree(
        EulerLCA(p), List[Int](length=n - 1, fill_with=lambda i: n - i - 1)
    )
    assert_equal(len(tree.vertices), n)
    for i in range(1, n):
        assert_equal(tree.parents[i], 0)
        assert_equal(tree.lengths[i], 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
