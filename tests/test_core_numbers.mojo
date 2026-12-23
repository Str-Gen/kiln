from std.collections import Set
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import SimpleUndirectedGraph, UndirectedEdge, core_numbers

comptime E = UndirectedEdge


def _check(n: Int, edges: List[E]) raises:
    var g = SimpleUndirectedGraph(n, edges)
    var result = core_numbers(g)
    assert_equal(g.edge_count(), len(edges))
    assert_equal(len(result), n)
    for k in range(n + 1):
        # Restart from the whole graph. Recount each degree in every round.
        var live = List[Bool](length=n, fill=True)
        var changed = True
        while changed:
            changed = False
            var degree = List[Int](length=n, fill=0)
            for e in edges:
                if live[e.u] and live[e.v]:
                    degree[e.u] += 1
                    degree[e.v] += 1
            for v in range(n):
                if live[v] and degree[v] < k:
                    live[v] = False
                    changed = True
        for v in range(n):
            assert_equal(result[v] >= k, live[v])


def test_exhaustive_pruning() raises:
    for n in range(7):
        for mask in range(1 << (n * (n - 1) // 2)):
            var edges = List[E]()
            var bit = 0
            for v in range(n):
                for u in range(v):
                    if mask & (1 << bit):
                        edges.append(E(u, v))
                    bit += 1
            _check(n, edges)


def test_simple_adjacency_and_rejections() raises:
    var edges: List[E] = [E(2, 0), E(1, 2), E(0, 2), E(3, 2), E(2, 1)]
    var g = SimpleUndirectedGraph(5, edges)
    edges.clear()
    assert_equal(g.vertex_count(), 5)
    assert_equal(g.edge_count(), 3)
    assert_equal(g.degree(4), 0)
    assert_equal(g.degree(2), 3)
    var row = List[Int]()
    for v in g.neighbors(2):
        row.append(v)
    assert_equal(row, [0, 1, 3])
    var distinct = Set[Tuple[Int, Int]]()
    for u in range(5):
        for v in g.neighbors(u):
            assert_true((u, v) not in distinct)
            distinct.add((u, v))
    assert_equal(len(distinct), 6)
    for pair in distinct:
        assert_true((pair[1], pair[0]) in distinct)
    assert_equal(core_numbers(g), [1, 1, 1, 1, 0])
    for bad in [Int.min, -1, 5, Int.max]:
        with assert_raises():
            _ = g.neighbors(bad)
        with assert_raises():
            _ = g.degree(bad)
        with assert_raises():
            _ = SimpleUndirectedGraph(5, [E(1, bad)])
    for n in [Int.min, -1, Int.max]:
        with assert_raises():
            _ = SimpleUndirectedGraph(n, [])
    with assert_raises():
        _ = SimpleUndirectedGraph(5, [E(1, 2), E(0, 0)])


def test_degree_extremes_and_disjoint_cores() raises:
    var edges = List[E]()
    for v in range(1, 32769):
        edges.append(E(v, 0))
    for v in range(32769, 32834):
        for u in range(32769, v):
            edges.append(E(v, u))
    var g = SimpleUndirectedGraph(32835, edges)
    var cores = core_numbers(g)
    for i in range(32769):
        assert_equal(cores[i], 1)
    for i in range(32769, 32834):
        assert_equal(cores[i], 64)
    assert_equal(cores[32834], 0)
    cores[0] = 99
    assert_equal(core_numbers(g)[0], 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
