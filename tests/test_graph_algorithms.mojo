"""Graph traversal contracts against independent small-graph models."""
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import (
    AdjacencyListGraph,
    breadth_first_search,
    depth_first_search,
    topological_order,
    topological_sort,
    BFSResult,
)


@fieldwise_init
struct Edge(Copyable, Movable):
    var source: Int
    var destination: Int


def recursive_visit(
    vertex: Int,
    edges: List[Edge],
    mut visited: List[Bool],
    mut parents: List[Int],
    mut discovery: List[Int],
    mut finish: List[Int],
):
    # Only used on small graphs. Scan independent edge log, never graph methods.
    visited[vertex] = True
    discovery.append(vertex)
    for edge in edges:
        if edge.source == vertex and not visited[edge.destination]:
            parents[edge.destination] = vertex
            recursive_visit(
                edge.destination, edges, visited, parents, discovery, finish
            )
    finish.append(vertex)


def check_small(graph: AdjacencyListGraph, edges: List[Edge]) raises:
    var n = graph.vertex_count()
    var csr = graph.to_csr()
    # Floyd-Warshall reachability and shortest distance, independent of BFS/DFS.
    var distance = List[Int](length=n * n, fill=n + 1)
    var reach = List[Bool](length=n * n, fill=False)
    for vertex in range(n):
        distance[vertex * n + vertex] = 0
    for edge in edges:
        reach[edge.source * n + edge.destination] = True
        if edge.source != edge.destination:
            distance[edge.source * n + edge.destination] = 1
    for k in range(n):
        for i in range(n):
            for j in range(n):
                var candidate = distance[i * n + k] + distance[k * n + j]
                if candidate < distance[i * n + j]:
                    distance[i * n + j] = candidate
                reach[i * n + j] = reach[i * n + j] or (
                    reach[i * n + k] and reach[k * n + j]
                )
    for source in range(n):
        var bfs = breadth_first_search(graph, source)
        var packed = breadth_first_search(csr, source)
        assert_equal(bfs.distances, packed.distances)
        assert_equal(bfs.parents, packed.parents)
        assert_equal(bfs.order, packed.order)
        for vertex in range(n):
            var path = bfs.path_to(vertex)
            assert_equal(len(path), bfs.distances[vertex] + 1)
            if path:
                assert_equal(path[0], source)
                assert_equal(path[len(path) - 1], vertex)
            for i in range(1, len(path)):
                assert_true(graph.has_edge(path[i - 1], path[i]))
        var seen = List[Bool](length=n, fill=False)
        var previous = -1
        for vertex in bfs.order:
            assert_false(seen[vertex])
            seen[vertex] = True
            assert_true(bfs.distances[vertex] >= previous)
            previous = bfs.distances[vertex]
        assert_equal(bfs.order[0], source)
        for vertex in range(n):
            var expected = distance[source * n + vertex]
            if expected > n:
                expected = -1
            assert_equal(bfs.distances[vertex], expected)
            assert_equal(seen[vertex], expected != -1)
            if vertex == source or expected == -1:
                assert_equal(bfs.parents[vertex], -1)
            else:
                var parent = bfs.parents[vertex]
                assert_true(parent >= 0 and parent < n)
                assert_equal(bfs.distances[parent] + 1, expected)
                var exists = False
                for edge in edges:
                    exists = exists or (
                        edge.source == parent and edge.destination == vertex
                    )
                assert_true(exists)
    var expected_parents = List[Int](length=n, fill=-1)
    var visited = List[Bool](length=n, fill=False)
    var discovery = List[Int]()
    var finish = List[Int]()
    var roots = List[Int]()
    for root in range(n):
        if not visited[root]:
            roots.append(root)
            recursive_visit(
                root, edges, visited, expected_parents, discovery, finish
            )
    var cyclic = False
    for vertex in range(n):
        cyclic = cyclic or reach[vertex * n + vertex]
    var dfs = depth_first_search(graph)
    var packed_dfs = depth_first_search(csr)
    assert_equal(dfs.parents, expected_parents)
    assert_equal(dfs.roots, roots)
    assert_equal(dfs.discovery_order, discovery)
    assert_equal(dfs.finish_order, finish)
    assert_equal(dfs.has_cycle, cyclic)
    assert_equal(packed_dfs.parents, dfs.parents)
    assert_equal(packed_dfs.roots, dfs.roots)
    assert_equal(packed_dfs.discovery_order, dfs.discovery_order)
    assert_equal(packed_dfs.finish_order, dfs.finish_order)
    assert_equal(packed_dfs.has_cycle, cyclic)
    if cyclic:
        with assert_raises():
            _ = topological_order(graph)
        with assert_raises():
            _ = topological_order(csr)
    else:
        var order = topological_order(graph)
        assert_equal(order, topological_order(csr))
        assert_equal(len(order), n)
        var position = List[Int](length=n, fill=-1)
        for i in range(n):
            assert_equal(order[i], finish[n - 1 - i])
            assert_equal(position[order[i]], -1)
            position[order[i]] = i
        for edge in edges:
            assert_true(position[edge.source] < position[edge.destination])


def test_exhaustive_small_graphs() raises:
    var empty = AdjacencyListGraph()
    check_small(empty, List[Edge]())
    # All directed graphs on 1..3 vertices, including self-loops.
    for n in range(1, 4):
        for mask in range(1 << (n * n)):
            var graph = AdjacencyListGraph(n)
            var edges = List[Edge]()
            for i in range(n * n):
                if mask & (1 << i):
                    graph.add_edge(i // n, i % n)
                    edges.append(Edge(i // n, i % n))
            check_small(graph, edges)


def test_parallel_edges_and_neighbor_order() raises:
    # All length-four edge sequences on two vertices: row order and duplicates.
    for code in range(256):
        var graph = AdjacencyListGraph(2)
        var edges = List[Edge]()
        var digits = code
        for _ in range(4):
            var edge = digits % 4
            digits //= 4
            graph.add_edge(edge // 2, edge % 2)
            edges.append(Edge(edge // 2, edge % 2))
        check_small(graph, edges)
    var graph = AdjacencyListGraph(5)
    graph.add_edge(0, 2)
    graph.add_edge(0, 1)
    graph.add_edge(0, 2)
    graph.add_edge(2, 3)
    graph.add_edge(1, 3)
    var bfs = breadth_first_search(graph, 0)
    assert_equal(bfs.order, [0, 2, 1, 3])
    assert_equal(bfs.parents, [-1, 0, 0, 2, -1])
    var dfs = depth_first_search(graph)
    assert_equal(dfs.discovery_order, [0, 2, 3, 1, 4])
    assert_equal(dfs.finish_order, [3, 2, 1, 0, 4])
    assert_false(dfs.has_cycle)


def test_seeded_graphs() raises:
    var state = UInt64(20261001)
    for trial in range(64):
        var n = 4 + trial % 7
        var graph = AdjacencyListGraph(n)
        var edges = List[Edge]()
        for _ in range(3 * n):
            state = state * UInt64(6364136223846793005) + UInt64(
                1442695040888963407
            )
            var source = Int((state >> 32) % UInt64(n))
            var destination = Int((state >> 16) % UInt64(n))
            if trial % 2 == 0:
                if source >= destination:
                    continue
            graph.add_edge(source, destination)
            edges.append(Edge(source, destination))
        check_small(graph, edges)


def test_invalid_inputs_and_indexed_graph_access() raises:
    for n in [0, 1, 4]:
        var graph = AdjacencyListGraph(n)
        if n > 0:
            graph.add_edge(0, n - 1)
            graph.add_edge(0, 0)
        var csr = graph.to_csr()
        for invalid in [-1, n, Int.min, Int.max]:
            with assert_raises():
                _ = breadth_first_search(graph, invalid)
            with assert_raises():
                _ = breadth_first_search(csr, invalid)
            with assert_raises():
                _ = graph.out_degree(invalid)
            with assert_raises():
                _ = csr.out_degree(invalid)
            with assert_raises():
                _ = graph.neighbor_at(invalid, 0)
            with assert_raises():
                _ = csr.neighbor_at(invalid, 0)
        for vertex in range(n):
            assert_equal(graph.out_degree(vertex), len(graph.neighbors(vertex)))
            assert_equal(csr.out_degree(vertex), graph.out_degree(vertex))
            for i in range(graph.out_degree(vertex)):
                assert_equal(
                    graph.neighbor_at(vertex, i), graph.neighbors(vertex)[i]
                )
                assert_equal(
                    csr.neighbor_at(vertex, i), graph.neighbor_at(vertex, i)
                )
            for invalid in [-1, graph.out_degree(vertex), Int.min, Int.max]:
                with assert_raises():
                    _ = graph.neighbor_at(vertex, invalid)
                with assert_raises():
                    _ = csr.neighbor_at(vertex, invalid)


def test_deep_chain_disconnected_cycle_and_owned_results() raises:
    var n = 20000
    var graph = AdjacencyListGraph(n)
    for i in range(n - 1):
        graph.add_edge(i, i + 1)
    var csr = graph.to_csr()
    var dfs = depth_first_search(graph)
    var packed = depth_first_search(csr)
    assert_equal(dfs.finish_order, packed.finish_order)
    assert_false(dfs.has_cycle)
    var order = topological_order(csr)
    var bfs = breadth_first_search(graph, 0)
    for i in range(n):
        assert_equal(dfs.discovery_order[i], i)
        assert_equal(dfs.finish_order[i], n - 1 - i)
        assert_equal(dfs.parents[i], i - 1)
        assert_equal(order[i], i)
        assert_equal(bfs.distances[i], i)
    var saved = bfs.copy()
    var saved_dfs = dfs.copy()
    bfs.distances[1] = -9
    dfs.parents[1] = -9
    graph = AdjacencyListGraph(4)
    csr = graph.to_csr()
    assert_equal(csr.vertex_count(), 4)
    assert_equal(saved.distances[n - 1], n - 1)
    assert_equal(saved.distances[1], 1)
    assert_equal(saved_dfs.parents[1], 0)
    assert_equal(saved_dfs.finish_order[0], n - 1)
    graph.add_edge(2, 3)
    graph.add_edge(3, 2)
    assert_equal(breadth_first_search(graph, 0).distances, [0, -1, -1, -1])
    assert_true(depth_first_search(graph).has_cycle)
    with assert_raises():
        _ = topological_order(graph)


def test_path_to_rejects_bad_vertices_and_edited_parents() raises:
    var graph = AdjacencyListGraph(4)
    graph.add_edge(0, 1)
    graph.add_edge(1, 2)
    var bfs = breadth_first_search(graph, 0)
    assert_equal(bfs.path_to(0), [0])
    assert_equal(bfs.path_to(2), [0, 1, 2])
    assert_equal(len(bfs.path_to(3)), 0)
    for bad in [Int.min, -1, 4, Int.max]:
        with assert_raises():
            _ = bfs.path_to(bad)
    for parent in [2, 1, 4, -2]:
        var edited: BFSResult = bfs.copy()
        edited.parents[1] = parent
        with assert_raises():
            _ = edited.path_to(2)
    bfs.parents.clear()
    with assert_raises():
        _ = bfs.path_to(2)


def test_topological_sort_is_topological_order() raises:
    var graph = AdjacencyListGraph(70)
    assert_equal(topological_sort(graph), topological_order(graph))
    for i in range(69):
        graph.add_edge(69 - i, (i * 11) % (69 - i))
    var order = topological_sort(graph)
    assert_equal(order, topological_order(graph))
    var rank = List[Int](length=70, fill=-1)
    for i in range(70):
        rank[order[i]] = i
    for u in range(70):
        for v in graph.neighbors(u):
            assert_true(rank[u] < rank[v])
    graph.add_edge(0, 69)
    graph.add_edge(69, 0)
    with assert_raises():
        _ = topological_sort(graph)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
