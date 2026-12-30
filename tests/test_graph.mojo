"""Durable graph contracts checked against a flat insertion-log model."""

from std.sys import size_of
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import AdjacencyListGraph, CSRGraph


@fieldwise_init
struct Edge(Copyable, Movable):
    var source: Int
    var destination: Int


def check_snapshot(csr: CSRGraph, vertices: Int, model: List[Edge]) raises:
    assert_equal(csr.vertex_count(), vertices)
    assert_equal(csr.edge_count(), len(model))
    assert_equal(len(csr._offsets), vertices + 1)
    assert_equal(csr._offsets[0], 0)
    assert_equal(csr._offsets[vertices], len(model))
    for vertex in range(vertices):
        assert_true(csr._offsets[vertex] <= csr._offsets[vertex + 1])
        var neighbors = csr.neighbors(vertex)
        var index = 0
        # Independent model: filter the global insertion log by source.
        for edge in model:
            if edge.source == vertex:
                assert_true(index < len(neighbors))
                assert_equal(neighbors[index], edge.destination)
                index += 1
        assert_equal(len(neighbors), index)
        for destination in neighbors:
            assert_true(destination >= 0 and destination < vertices)


def check_graph(graph: AdjacencyListGraph, model: List[Edge]) raises:
    assert_equal(graph.edge_count(), len(model))
    var csr = graph.to_csr()
    check_snapshot(csr, graph.vertex_count(), model)
    for vertex in range(graph.vertex_count()):
        var neighbors = graph.neighbors(vertex)
        var packed = csr.neighbors(vertex)
        assert_equal(len(neighbors), len(packed))
        for target in range(graph.vertex_count()):
            var present = False
            for edge in model:
                present = present or (
                    edge.source == vertex and edge.destination == target
                )
            assert_equal(graph.has_edge(vertex, target), present)
        for i in range(len(neighbors)):
            assert_equal(neighbors[i], packed[i])


def test_empty_and_isolated() raises:
    var model = List[Edge]()
    var empty = AdjacencyListGraph()
    assert_equal(empty.vertex_count(), 0)
    check_graph(empty, model)
    var empty_copy = empty.copy()
    check_graph(empty_copy, model)
    var snapshot = empty.to_csr()
    var snapshot_copy = snapshot.copy()
    check_snapshot(snapshot_copy, 0, model)
    with assert_raises():
        empty.add_edge(0, 0)
    with assert_raises():
        _ = empty.neighbors(0)
    with assert_raises():
        _ = snapshot.neighbors(0)
    for vertices in range(1, 20):
        var graph = AdjacencyListGraph(vertices)
        assert_equal(graph.vertex_count(), vertices)
        check_graph(graph, model)


def test_loops_parallel_and_order() raises:
    var graph = AdjacencyListGraph(5)
    var model = List[Edge]()
    var sources = [2, 0, 2, 2, 0, 2, 3, 2]
    var destinations = [4, 0, 1, 4, 0, 2, 3, 0]
    for i in range(len(sources)):
        graph.add_edge(sources[i], destinations[i])
        model.append(Edge(sources[i], destinations[i]))
        check_graph(graph, model)
    assert_equal(len(graph.neighbors(2)), 5)
    assert_equal(len(graph.neighbors(1)), 0)
    assert_equal(len(graph.neighbors(4)), 0)


def test_exhaustive_small_sequences() raises:
    # Every length 0..5 sequence over the four possible directed edges on 2 IDs.
    var cases = 1
    for length in range(6):
        for code in range(cases):
            var graph = AdjacencyListGraph(2)
            var model = List[Edge]()
            var digits = code
            for _ in range(length):
                var choice = digits % 4
                digits //= 4
                var source = choice // 2
                var destination = choice % 2
                graph.add_edge(source, destination)
                model.append(Edge(source, destination))
            check_graph(graph, model)
        cases *= 4


def test_deterministic_sequences_and_skew() raises:
    var sizes = [1, 2, 7, 31, 65]
    var state = UInt64(20260930)
    for vertices in sizes:
        var graph = AdjacencyListGraph(vertices)
        var model = List[Edge]()
        for step in range(1025):
            state = state * UInt64(6364136223846793005) + UInt64(
                1442695040888963407
            )
            var source = Int((state >> 32) % UInt64(vertices))
            var destination = Int((state >> 16) % UInt64(vertices))
            if step % 4 != 0:
                source = 0
            graph.add_edge(source, destination)
            model.append(Edge(source, destination))
            if step < 10 or step % 127 == 0:
                check_graph(graph, model)
        check_graph(graph, model)
    # One high-degree hub, many isolated vertices, growth beyond powers of two.
    var hub = AdjacencyListGraph(128)
    var model = List[Edge]()
    for step in range(4097):
        hub.add_edge(0, step % 3)
        model.append(Edge(0, step % 3))
    check_graph(hub, model)


def test_copies_snapshots_and_moves() raises:
    var graph = AdjacencyListGraph(4)
    graph.add_edge(0, 3)
    graph.add_edge(0, 1)
    graph.add_edge(2, 2)
    var model = List[Edge]()
    model.append(Edge(0, 3))
    model.append(Edge(0, 1))
    model.append(Edge(2, 2))
    var copied = graph.copy()
    var snapshot = CSRGraph(graph)
    var snapshot_copy = snapshot.copy()
    # Grow both existing and previously empty rows, independently.
    graph.add_edge(0, 2)
    graph.add_edge(1, 1)
    check_graph(copied, model)
    copied.add_edge(3, 0)
    check_snapshot(snapshot, 4, model)
    check_snapshot(snapshot_copy, 4, model)
    assert_equal(len(graph.neighbors(3)), 0)
    assert_equal(len(copied.neighbors(1)), 0)
    model.append(Edge(3, 0))
    var moved = copied^
    check_graph(moved, model)
    var moved_snapshot = snapshot_copy^
    _ = model.pop()
    check_snapshot(moved_snapshot, 4, model)
    # Snapshots and deep copies survive replacement of their sources.
    graph = AdjacencyListGraph()
    snapshot = graph.to_csr()
    assert_equal(snapshot.vertex_count(), 0)
    check_snapshot(moved_snapshot, 4, model)


def test_invalid_endpoints_do_not_mutate() raises:
    with assert_raises():
        _ = AdjacencyListGraph(-1)
    comptime MAX_INT = ((1 << (size_of[Int]() * 8 - 2)) - 1) * 2 + 1
    with assert_raises():
        _ = AdjacencyListGraph(MAX_INT)
    var graph = AdjacencyListGraph(3)
    graph.add_edge(0, 2)
    var model = List[Edge]()
    model.append(Edge(0, 2))
    var invalid = [-1, -100, 3, 4, 100, MAX_INT, -MAX_INT - 1]
    for bad in invalid:
        for valid in range(3):
            with assert_raises():
                graph.add_edge(bad, valid)
            check_graph(graph, model)
            with assert_raises():
                graph.add_edge(valid, bad)
            check_graph(graph, model)
        with assert_raises():
            graph.add_edge(bad, bad)
        with assert_raises():
            _ = graph.neighbors(bad)
        for valid in range(3):
            with assert_raises():
                _ = graph.has_edge(bad, valid)
            with assert_raises():
                _ = graph.has_edge(valid, bad)
        var csr = graph.to_csr()
        with assert_raises():
            _ = csr.neighbors(bad)
        check_graph(graph, model)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
