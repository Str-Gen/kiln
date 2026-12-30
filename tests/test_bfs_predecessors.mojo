"""Verify every parent, edge position and reconstructed path."""
from std.testing import TestSuite, assert_equal, assert_false, assert_raises
from datastructures import (
    AdjacencyListGraph,
    CSRGraph,
    BFSEventKind,
    bfs_predecessors,
    breadth_first_search,
)
from bfs_event_model import Arcs, graph_from


def test_all_witnesses() raises:
    for mask in range(512):
        var edges = Arcs()
        for i in range(9):
            if (mask >> i) & 1:
                edges.append((i % 3, i // 3))
                if (mask + i) % 3 == 0:
                    edges.append((i % 3, i // 3))
        var g = graph_from(3, edges)
        var csr = CSRGraph(g)
        for source in range(3):
            var full = breadth_first_search(g, source)
            for d in range(3):
                var tree = bfs_predecessors(csr, source, depth_limit=d)
                assert_equal(len(tree), 3)
                for v in range(3):
                    var distance = full.distances[v]
                    if distance > d:
                        distance = -1
                    assert_equal(tree.distance_to(v), distance)
                    var edge = tree.edge_to(v)
                    var path = tree.path_to(v)
                    assert_equal(len(path), max(distance, 0))
                    if distance <= 0:
                        assert_false(edge)
                        continue
                    assert_equal(edge.value().vertex, full.parents[v])
                    assert_equal(
                        edge.value().row_index, path[distance - 1].row_index
                    )
                    var u = source
                    for j in range(distance):
                        var e = path[j]
                        assert_equal(e.kind, BFSEventKind.tree_edge)
                        assert_equal(e.vertex, u)
                        assert_equal(e.depth, j)
                        assert_equal(e.vertex, full.parents[e.target])
                        assert_equal(g.neighbor_at(u, e.row_index), e.target)
                        for i in range(e.row_index):
                            assert_equal(g.neighbor_at(u, i) == e.target, False)
                        u = e.target
                    assert_equal(u, v)


def test_owned_deep_chain() raises:
    var g = AdjacencyListGraph(20001)
    for i in range(20000):
        g.add_edge(i, i)
        g.add_edge(i, i + 1)
    var t = bfs_predecessors(g, 0)
    g.add_edge(0, 20000)
    _ = g^
    var c = t.copy()
    _ = t^
    var path = c.path_to(20000)
    _ = c^
    assert_equal(len(path), 20000)
    for i in range(len(path)):
        assert_equal(path[i].row_index, 1)
        assert_equal(path[i].target, i + 1)


def test_bounds() raises:
    with assert_raises():
        _ = bfs_predecessors(AdjacencyListGraph(), 0)
    var g = AdjacencyListGraph(1)
    with assert_raises():
        _ = bfs_predecessors(g, 0, depth_limit=-1)
    var tree = bfs_predecessors(g, 0)
    for v in [-1, 1, Int.max]:
        with assert_raises():
            _ = tree.distance_to(v)
        with assert_raises():
            _ = tree.edge_to(v)
        with assert_raises():
            _ = tree.path_to(v)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
