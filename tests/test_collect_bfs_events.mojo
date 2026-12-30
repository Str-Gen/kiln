"""Color classification and exact event order in both built-in graphs."""
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    AdjacencyListGraph,
    CSRGraph,
    BFSEventKind,
    collect_bfs_events,
    breadth_first_search,
)
from bfs_event_model import Arcs, graph_from, model, check


def test_all_three_vertices() raises:
    for mask in range(512):
        var edges = Arcs()
        for i in range(9):
            if (mask >> i) & 1:
                edges.append((i % 3, i // 3))
        var g = graph_from(3, edges)
        var csr = CSRGraph(g)
        for source in range(3):
            var expected = model(3, source, edges)
            var actual = collect_bfs_events(g, source)
            check(actual, expected)
            check(collect_bfs_events(csr, source), expected)
            var baseline = breadth_first_search(g, source)
            var j = 0
            for event in actual:
                if event.kind == BFSEventKind.discover:
                    assert_equal(event.vertex, baseline.order[j])
                    assert_equal(event.depth, baseline.distances[event.vertex])
                    j += 1
            assert_equal(j, len(baseline.order))


def test_parallel() raises:
    var edges: Arcs = [
        (0, 0),
        (0, 1),
        (1, 0),
        (0, 1),
        (1, 2),
        (2, 0),
        (2, 2),
        (3, 3),
    ]
    var g = graph_from(4, edges)
    var snapshot = collect_bfs_events(g, 0)
    g.add_edge(0, 3)
    _ = g^
    check(snapshot, model(4, 0, edges))


def test_invalid() raises:
    for n in range(3):
        var g = AdjacencyListGraph(n)
        for source in [-1, n, Int.max]:
            with assert_raises():
                _ = collect_bfs_events(g, source)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
