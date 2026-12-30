from std.testing import (
    assert_equal,
    assert_false,
    assert_true,
    assert_raises,
    TestSuite,
)
from datastructures import (
    WeightedEdge,
    dijkstra,
    kruskal,
    DijkstraResult,
)


def check_paths(n: Int, edges: List[WeightedEdge], source: Int) raises:
    # Independent Bellman-Ford scans, restricted to small nonnegative weights.
    var expected = List[Int64](length=n, fill=-1)
    expected[source] = 0
    for _ in range(n - 1):
        for edge in edges:
            if expected[edge.source] != -1:
                var candidate = expected[edge.source] + edge.weight
                if (
                    expected[edge.destination] == -1
                    or candidate < expected[edge.destination]
                ):
                    expected[edge.destination] = candidate
    var result = dijkstra(n, edges, source)
    assert_equal(len(result.distances), n)
    assert_equal(len(result.parents), n)
    assert_equal(len(result.parent_edges), n)
    for v in range(n):
        assert_equal(result.distances[v], expected[v])
        var path = result.path_to(v)
        assert_equal(len(path) == 0, expected[v] == -1)
        if path:
            assert_equal(path[0], source)
            assert_equal(path[len(path) - 1], v)
        for i in range(1, len(path)):
            assert_equal(result.parents[path[i]], path[i - 1])
        if v == source or expected[v] == -1:
            assert_equal(result.parents[v], -1)
            assert_equal(result.parent_edges[v], -1)
            continue
        var current = v
        var hops = 0
        var path_sum = Int64(0)
        while current != source:
            assert_true(hops < n)
            var index = result.parent_edges[current]
            assert_true(0 <= index < len(edges))
            assert_equal(edges[index].destination, current)
            assert_equal(edges[index].source, result.parents[current])
            assert_equal(
                result.distances[current],
                result.distances[result.parents[current]] + edges[index].weight,
            )
            path_sum += edges[index].weight
            current = result.parents[current]
            hops += 1
        assert_equal(path_sum, expected[v])


def labels_for(n: Int, edges: List[WeightedEdge], mask: Int) -> List[Int]:
    # Deliberately simple component model: relabel every vertex on each join.
    var labels = List[Int]()
    for v in range(n):
        labels.append(v)
    for i in range(len(edges)):
        if mask & (1 << i):
            var a = labels[edges[i].source]
            var b = labels[edges[i].destination]
            for v in range(n):
                if labels[v] == b:
                    labels[v] = a
    return labels^


def check_forest(n: Int, edges: List[WeightedEdge]) raises:
    # Enumerate all edge subsets; no heap/DSU or greedy oracle is used.
    var full = labels_for(n, edges, (1 << len(edges)) - 1)
    var component_count = 0
    for v in range(n):
        var first = True
        for u in range(v):
            if full[u] == full[v]:
                first = False
        component_count += Int(first)
    var required = n - component_count
    var optimum = Int64.max
    for mask in range(1 << len(edges)):
        var count = 0
        var weight = Int64(0)
        for i in range(len(edges)):
            if mask & (1 << i):
                count += 1
                weight += edges[i].weight
        if count != required:
            continue
        var labels = labels_for(n, edges, mask)
        var matches = True
        for v in range(n):
            for u in range(n):
                if (labels[v] == labels[u]) != (full[v] == full[u]):
                    matches = False
        if matches:
            optimum = min(optimum, weight)
    var result = kruskal(n, edges)
    assert_equal(result.component_count, component_count)
    assert_equal(len(result.edge_indices), required)
    assert_equal(result.total_weight, optimum)
    var actual_mask = 0
    var actual_sum = Int64(0)
    for position in range(len(result.edge_indices)):
        var i = result.edge_indices[position]
        assert_true(0 <= i < len(edges))
        assert_equal(actual_mask & (1 << i), 0)
        actual_mask |= 1 << i
        actual_sum += edges[i].weight
        assert_true(edges[i].source != edges[i].destination)
        if position > 0:
            var previous = result.edge_indices[position - 1]
            assert_true(
                edges[previous].weight < edges[i].weight
                or (edges[previous].weight == edges[i].weight and previous < i)
            )
    assert_equal(actual_sum, result.total_weight)
    var actual_labels = labels_for(n, edges, actual_mask)
    for u in range(n):
        for v in range(n):
            assert_equal(
                actual_labels[u] == actual_labels[v], full[u] == full[v]
            )


def test_exhaustive_directed_graphs() raises:
    # Every 3-vertex directed loop-free graph with absent/zero/two edges.
    for code in range(729):
        var state = code
        var edges = List[WeightedEdge]()
        for u in range(3):
            for v in range(3):
                if u == v:
                    continue
                var digit = state % 3
                state //= 3
                if digit:
                    edges.append(WeightedEdge(u, v, Int64(2 * (digit - 1))))
        for source in range(3):
            check_paths(3, edges, source)


def test_exhaustive_undirected_graphs() raises:
    # Every 4-vertex simple graph with absent/-1/+2 edges.
    for code in range(729):
        var state = code
        var edges = List[WeightedEdge]()
        for u in range(4):
            for v in range(u + 1, 4):
                var digit = state % 3
                state //= 3
                if digit:
                    edges.append(WeightedEdge(u, v, Int64(3 * digit - 4)))
        check_forest(4, edges)


def test_seeded_multigraphs() raises:
    var state = UInt64(20261001)
    for sample in range(180):
        var n = 1 + sample % 7
        var edges = List[WeightedEdge]()
        var nonnegative = List[WeightedEdge]()
        for _ in range(sample % 11):
            state = state * 6364136223846793005 + 1442695040888963407
            var u = Int((state >> 32) % UInt64(n))
            var v = Int((state >> 16) % UInt64(n))
            var weight = Int64(state % 13)
            edges.append(WeightedEdge(u, v, weight - 6))
            nonnegative.append(WeightedEdge(u, v, weight))
        for source in range(n):
            check_paths(n, nonnegative, source)
        check_forest(n, edges)


def test_empty_invalid_and_unchanged_inputs() raises:
    var empty = List[WeightedEdge]()
    var forest = kruskal(0, empty)
    assert_equal(forest.component_count, 0)
    assert_equal(forest.total_weight, 0)
    assert_equal(len(forest.edge_indices), 0)
    check_forest(5, empty)
    check_paths(1, empty, 0)
    for count in [-1, Int.max]:
        with assert_raises():
            _ = kruskal(count, empty)
        with assert_raises():
            _ = dijkstra(count, empty, 0)
    with assert_raises():
        _ = dijkstra(0, empty, 0)
    for source in [-1, 2]:
        with assert_raises():
            _ = dijkstra(2, empty, source)
    for u in [-1, 2]:
        var bad: List[WeightedEdge] = [WeightedEdge(u, 0, 1)]
        with assert_raises():
            _ = dijkstra(2, bad, 0)
        with assert_raises():
            _ = kruskal(2, bad)
        bad[0] = WeightedEdge(0, u, 1)
        with assert_raises():
            _ = dijkstra(2, bad, 0)
        with assert_raises():
            _ = kruskal(2, bad)
        assert_equal(bad[0].destination, u)
    var negative: List[WeightedEdge] = [WeightedEdge(1, 1, -1)]
    with assert_raises():
        _ = dijkstra(2, negative, 0)
    assert_equal(negative[0].weight, -1)
    assert_equal(kruskal(2, negative).total_weight, 0)


def test_ties_zero_cycles_and_owned_results() raises:
    var edges: List[WeightedEdge] = [
        WeightedEdge(0, 2, 0),
        WeightedEdge(0, 1, 0),
        WeightedEdge(1, 2, 0),
        WeightedEdge(2, 1, 0),
        WeightedEdge(2, 3, 5),
        WeightedEdge(1, 3, 5),
        WeightedEdge(1, 3, 5),
        WeightedEdge(0, 0, 0),
    ]
    var result = dijkstra(5, edges, 0)
    assert_equal(result.parent_edges[1], 1)
    assert_equal(result.parent_edges[2], 0)
    assert_equal(result.parent_edges[3], 5)
    assert_equal(result.distances[4], -1)
    check_paths(5, edges, 0)
    var forest = kruskal(5, edges)
    assert_equal(forest.edge_indices[0], 0)
    assert_equal(forest.edge_indices[1], 1)
    assert_equal(forest.edge_indices[2], 4)
    check_forest(5, edges)
    var paths_copy = result.copy()
    var forest_copy = forest.copy()
    result.distances[3] = 99
    forest.edge_indices[0] = -1
    edges.clear()
    var moved = paths_copy^
    assert_equal(moved.distances[3], 5)
    assert_equal(forest_copy.edge_indices[0], 0)
    assert_equal(forest_copy.total_weight, 5)


def test_dijkstra_numeric_limits() raises:
    var edges: List[WeightedEdge] = [
        WeightedEdge(0, 1, Int64.max),
        WeightedEdge(1, 2, 0),
        WeightedEdge(2, 1, Int64.max),
        WeightedEdge(3, 4, Int64.max),
        WeightedEdge(4, 3, Int64.max),
    ]
    var result = dijkstra(5, edges, 0)
    assert_equal(result.distances[1], Int64.max)
    assert_equal(result.distances[2], Int64.max)
    assert_equal(result.distances[3], -1)
    edges[1].weight = 1
    with assert_raises():
        _ = dijkstra(5, edges, 0)
    edges.append(WeightedEdge(0, 2, 7))
    assert_equal(dijkstra(5, edges, 0).distances[2], 7)
    # An overflow flag is encountered before a representable alternative.
    var alternative: List[WeightedEdge] = [
        WeightedEdge(0, 1, Int64.max - 2),
        WeightedEdge(0, 2, Int64.max - 1),
        WeightedEdge(1, 3, 10),
        WeightedEdge(2, 3, 1),
        WeightedEdge(3, 4, 0),
    ]
    result = dijkstra(5, alternative, 0)
    assert_equal(result.distances[3], Int64.max)
    assert_equal(result.distances[4], Int64.max)
    assert_equal(result.parent_edges[3], 3)


def test_kruskal_exact_sum_and_overflow() raises:
    # A sorted running sum underflows, but the exact final sum is -2.
    var edges: List[WeightedEdge] = [
        WeightedEdge(0, 1, Int64.min),
        WeightedEdge(1, 2, Int64.min),
        WeightedEdge(2, 3, Int64.max),
        WeightedEdge(3, 4, Int64.max),
    ]
    assert_equal(kruskal(5, edges).total_weight, -2)
    edges[0].weight = -Int64.max
    edges[1].weight = 0
    assert_equal(kruskal(5, edges).total_weight, Int64.max)
    var too_large: List[WeightedEdge] = [
        WeightedEdge(0, 1, Int64.max),
        WeightedEdge(1, 2, 1),
    ]
    with assert_raises():
        _ = kruskal(3, too_large)
    too_large[0].weight = Int64.min
    too_large[1].weight = -1
    with assert_raises():
        _ = kruskal(3, too_large)
    too_large[1].weight = 0
    assert_equal(kruskal(3, too_large).total_weight, Int64.min)


def test_deep_paths_and_repeated_decreases() raises:
    var edges = List[WeightedEdge]()
    for v in range(1, 4096):
        edges.append(WeightedEdge(v - 1, v, 1))
        edges.append(WeightedEdge(0, v, Int64(10000 + v)))
        edges.append(WeightedEdge(v, v, 0))
    var result = dijkstra(4097, edges, 0)
    for v in range(4096):
        assert_equal(result.distances[v], Int64(v))
        if v:
            assert_equal(result.parents[v], v - 1)
    assert_equal(result.distances[4096], -1)
    var forest = kruskal(4097, edges)
    assert_equal(forest.total_weight, 4095)
    assert_equal(forest.component_count, 2)
    assert_equal(len(forest.edge_indices), 4095)


def test_borrow_edge_subrange() raises:
    var edges = [
        WeightedEdge(-1, -1, -1),
        WeightedEdge(0, 1, 2),
        WeightedEdge(1, 2, 3),
        WeightedEdge(-1, -1, -1),
    ]
    var result = dijkstra(3, edges[1:3], 0)
    assert_equal(result.distances[2], 5)
    assert_equal(result.parent_edges[2], 1)
    var forest = kruskal(3, edges[1:3])
    assert_equal(forest.total_weight, 5)
    assert_equal(len(forest.edge_indices), 2)
    assert_equal(forest.edge_indices[0], 0)
    assert_equal(forest.edge_indices[1], 1)


def test_path_to_rejects_bad_vertices_and_edited_parents() raises:
    var edges: List[WeightedEdge] = [
        WeightedEdge(0, 1, 0),
        WeightedEdge(1, 2, 3),
    ]
    var result = dijkstra(4, edges, 0)
    assert_equal(result.path_to(0), [0])
    assert_equal(result.path_to(2), [0, 1, 2])
    assert_equal(len(result.path_to(3)), 0)
    for bad in [Int.min, -1, 4, Int.max]:
        with assert_raises():
            _ = result.path_to(bad)
    for parent in [2, 1, 4, -2]:
        var edited: DijkstraResult = result.copy()
        edited.parents[1] = parent
        with assert_raises():
            _ = edited.path_to(2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
