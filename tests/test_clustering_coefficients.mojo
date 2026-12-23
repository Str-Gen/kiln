from std.testing import TestSuite, assert_true, assert_equal
from datastructures import (
    SimpleUndirectedGraph,
    UndirectedEdge,
    clustering_coefficients,
)


def _make(n: Int, mask: Int) raises -> SimpleUndirectedGraph:
    var edges = List[UndirectedEdge]()
    var bit = 1
    for i in range(n):
        for j in range(i):
            if mask & bit:
                edges.append(UndirectedEdge(i, j))
                edges.append(UndirectedEdge(j, i))
            bit <<= 1
    return SimpleUndirectedGraph(n, edges)


def _has(g: SimpleUndirectedGraph, u: Int, v: Int) raises -> Bool:
    for x in g.neighbors(u):
        if x == v:
            return True
    return False


def _check(g: SimpleUndirectedGraph) raises:
    var n = g.vertex_count()
    var c = clustering_coefficients(g)
    assert_equal(len(c.local), n)
    var sum = 0.0
    var wedges = 0
    var closed = 0
    for i in range(n):
        var count = 0
        var hits = 0
        for u in g.neighbors(i):
            for v in g.neighbors(i):
                if u < v:
                    count += 1
                    hits += Int(_has(g, u, v))
        var local = Float64(hits) / Float64(max(count, 1))
        assert_true(abs(local - c.local[i]) <= 1e-14)
        sum += local
        wedges += count
        closed += hits
    assert_true(abs(c.mean - sum / Float64(max(n, 1))) <= 1e-14)
    assert_true(
        abs(c.transitivity - Float64(closed) / Float64(max(wedges, 1))) <= 1e-14
    )


def test_all_masks_and_isolates() raises:
    for n in range(6):
        for mask in range(1 << (n * (n - 1) // 2)):
            _check(_make(n, mask))


def test_cycle_star_clique() raises:
    var edges = List[UndirectedEdge]()
    for i in range(32):
        edges.append(UndirectedEdge(i, (i + 1) % 32))
    _check(SimpleUndirectedGraph(32, edges))
    edges.clear()
    for i in range(1, 32):
        edges.append(UndirectedEdge(i, 0))
    _check(SimpleUndirectedGraph(33, edges))
    for i in range(1, 32):
        for j in range(1, i):
            edges.append(UndirectedEdge(i, j))
    _check(SimpleUndirectedGraph(33, edges))


def test_different_averages() raises:
    var g = SimpleUndirectedGraph(
        5,
        [
            UndirectedEdge(0, 1),
            UndirectedEdge(0, 2),
            UndirectedEdge(1, 2),
            UndirectedEdge(2, 3),
        ],
    )
    var c = clustering_coefficients(g)
    assert_true(
        abs(c.mean - 7.0 / 15.0) < 1e-14 and abs(c.transitivity - 0.6) < 1e-14
    )
    assert_equal(c.local[3], 0.0)
    assert_equal(c.local[4], 0.0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
