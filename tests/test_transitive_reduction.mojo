from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import (
    AdjacencyListGraph,
    transitive_reduction,
    breadth_first_search,
)


def _omit(g: AdjacencyListGraph, u: Int, k: Int) raises -> AdjacencyListGraph:
    var h = AdjacencyListGraph(g.vertex_count())
    for i in range(g.vertex_count()):
        for j in range(g.out_degree(i)):
            if i != u or j != k:
                h.add_edge(i, g.neighbor_at(i, j))
    return h^


def test_minimal() raises:
    for mask in range(1024):
        var g = AdjacencyListGraph(5)
        var bit = 1
        for u in range(5):
            for v in range(u):
                if mask & bit:
                    g.add_edge(u, v)
                bit *= 2
        var h = transitive_reduction(g.to_csr())
        var essential = 0
        for u in range(5):
            var a = breadth_first_search(g, u)
            var b = breadth_first_search(h, u)
            for v in range(5):
                assert_equal(a.distances[v] >= 0, b.distances[v] >= 0)
            for k in range(g.out_degree(u)):
                if (
                    breadth_first_search(_omit(g, u, k), u).distances[
                        g.neighbor_at(u, k)
                    ]
                    < 0
                ):
                    essential += 1
            for k in range(h.out_degree(u)):
                assert_true(
                    breadth_first_search(_omit(h, u, k), u).distances[
                        h.neighbor_at(u, k)
                    ]
                    < 0
                )
        assert_equal(essential, h.edge_count())
    var d = AdjacencyListGraph(2)
    d.add_edge(1, 0)
    d.add_edge(1, 0)
    assert_equal(transitive_reduction(d).edge_count(), 1)
    d.add_edge(0, 1)
    with assert_raises():
        _ = transitive_reduction(d)
    assert_equal(transitive_reduction(AdjacencyListGraph()).vertex_count(), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
