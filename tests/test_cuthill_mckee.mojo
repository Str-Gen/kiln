from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import SimpleUndirectedGraph, UndirectedEdge, cuthill_mckee

comptime E = UndirectedEdge


def _check(n: Int, edges: List[E]) raises:
    # Build a Boolean matrix, then select each sibling by a fresh
    # minimum search over all unused IDs, independent of edge order.
    var matrix = List[Bool](length=n * n, fill=False)
    var degree = List[Int](length=n, fill=0)
    var old = 0
    for e in edges:
        if not matrix[e.u * n + e.v]:
            degree[e.u] += 1
            degree[e.v] += 1
            matrix[e.u * n + e.v] = True
            matrix[e.v * n + e.u] = True
        old = max(old, abs(e.u - e.v))
    var want = List[Int]()
    var starts = List[Int]()
    var seen = List[Bool](length=n, fill=False)
    var head = 0
    for root in range(n - 1, -1, -1):
        if seen[root]:
            continue
        starts.append(root)
        want.append(root)
        seen[root] = True
        while head < len(want):
            var u = want[head]
            head += 1
            while True:
                var pick = -1
                for v in range(n):
                    if (
                        matrix[u * n + v]
                        and not seen[v]
                        and (pick < 0 or degree[v] < degree[pick])
                    ):
                        pick = v
                if pick < 0:
                    break
                seen[pick] = True
                want.append(pick)
    var graph = SimpleUndirectedGraph(n, edges)
    for reverse in [False, True]:
        var result = cuthill_mckee(graph, starts, reverse=reverse)
        if reverse:
            want.reverse()
        assert_equal(result.order, want)
        assert_equal(len(result.inverse), n)
        for i in range(n):
            assert_equal(result.inverse[want[i]], i)
        var width = 0
        for i in range(n):
            for j in range(i):
                if matrix[want[i] * n + want[j]]:
                    width = max(width, i - j)
        assert_equal(result.bandwidth, width)
        assert_equal(result.original_bandwidth, old)


def test_all_simple_graphs_and_starts() raises:
    _check(0, [])
    for mask in range(1024):
        var edges = List[E]()
        var bit = 0
        for i in range(4, -1, -1):
            for j in range(i - 1, -1, -1):
                if mask & (1 << bit):
                    edges.append(E(i, j))
                    edges.append(E(j, i))
                bit += 1
        _check(5, edges)


def test_grid_and_separate_components() raises:
    var edges = List[E]()
    for row in range(7):
        for col in range(11):
            var u = row * 11 + col
            if row:
                edges.append(E(u - 11, u))
            if col:
                edges.append(E(u, u - 1))
    for u in range(78, 100):
        edges.append(E(77, u))
    _check(103, edges)
    var graph = SimpleUndirectedGraph(103, edges)
    var starts: List[Int] = [102, 0, 85, 101, 100]
    var answer = cuthill_mckee(graph, starts)
    starts.clear()
    var copy = answer.copy()
    answer.order[0] = 0
    assert_equal(copy.order[0], 102)
    assert_equal(copy.order[1], 0)
    assert_equal(copy.order[78], 85)
    assert_equal(copy.bandwidth, 21)
    assert_equal(copy.original_bandwidth, 22)


def test_long_path_large_fanout_and_regression() raises:
    var n = 32769
    var path = List[E]()
    var star = List[E]()
    for i in range(n - 1, 0, -1):
        path.append(E(i, i - 1))
        star.append(E(0, i))
    var line = SimpleUndirectedGraph(n, path)
    var one = cuthill_mckee(line, [n - 1])
    assert_equal(one.bandwidth, 1)
    for i in range(n):
        assert_equal(one.inverse[i], n - 1 - i)
    var interior = cuthill_mckee(line, [n // 2])
    assert_equal(interior.original_bandwidth, 1)
    assert_equal(interior.bandwidth, 2)
    var fan = cuthill_mckee(SimpleUndirectedGraph(n, star), [0])
    assert_equal(fan.bandwidth, n - 1)
    for i in range(n):
        assert_equal(fan.order[i], i)


def test_invalid_root_sets() raises:
    var g = SimpleUndirectedGraph(4, [E(0, 1), E(2, 3)])
    var invalid: List[List[Int]] = [
        [],
        [0],
        [1, 1],
        [2, 3],
        [1, 2, 3],
        [0, -1],
        [4, 2],
        [0, Int.max],
        [Int.min, 0],
    ]
    for starts in invalid:
        with assert_raises():
            _ = cuthill_mckee(g, starts)
    var good = cuthill_mckee(g, [3, 0], reverse=True)
    assert_equal(good.order, [1, 0, 2, 3])
    with assert_raises():
        _ = cuthill_mckee(SimpleUndirectedGraph(0, []), [0])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
