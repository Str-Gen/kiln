from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    SimpleUndirectedGraph,
    UndirectedEdge,
    triangle_counts,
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
    var expected = List[Int](length=n, fill=0)
    var total = 0
    for i in range(n):
        for j in range(i):
            if not _has(g, i, j):
                continue
            for k in range(j):
                if _has(g, i, k) and _has(g, j, k):
                    expected[i] += 1
                    expected[j] += 1
                    expected[k] += 1
                    total += 1
    var t = triangle_counts(g)
    assert_equal(t.per_vertex, expected)
    assert_true(Int(t.total) == total)
    var count = 0
    for x in t.per_vertex:
        count += x
    assert_true(3 * Int(t.total) == count)
    assert_true(t.probes >= t.total)


def test_all_simple_graphs_through_six() raises:
    for n in range(7):
        for mask in range(1 << (n * (n - 1) // 2)):
            _check(_make(n, mask))


def test_high_degree_star() raises:
    var edges = List[UndirectedEdge]()
    for i in range(1, 65537):
        edges.append(UndirectedEdge(65536, i - 1))
    var t = triangle_counts(SimpleUndirectedGraph(65537, edges))
    assert_true(t.total == 0 and t.probes == 0)
    with assert_raises():
        _ = SimpleUndirectedGraph(1, [UndirectedEdge(0, 0)])


def test_regular_dense_order() raises:
    var edges = List[UndirectedEdge]()
    for i in range(127, -1, -1):
        for j in range(i):
            edges.append(UndirectedEdge(j, i))
    var t = triangle_counts(SimpleUndirectedGraph(128, edges))
    assert_true(t.probes == t.total and t.total == 128 * 127 * 126 // 6)
    for count in t.per_vertex:
        assert_equal(count, 127 * 126 // 2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
