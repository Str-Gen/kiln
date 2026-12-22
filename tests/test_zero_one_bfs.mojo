from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import WeightedEdge, DijkstraResult, dijkstra, zero_one_bfs


def _verify(
    n: Int, edges: List[WeightedEdge], source: Int, result: DijkstraResult
) raises:
    var reference = dijkstra(n, edges, source)
    assert_equal(result.distances, reference.distances)
    assert_equal(len(result.parents), n)
    assert_equal(len(result.parent_edges), n)
    for i in range(n):
        if i == source or result.distances[i] < 0:
            assert_equal(result.parents[i], -1)
            assert_equal(result.parent_edges[i], -1)
            continue
        var u = i
        var total = Int64(0)
        var steps = 0
        while u != source:
            steps += 1
            assert_true(steps < n)
            var k = result.parent_edges[u]
            assert_true(k >= 0 and k < len(edges))
            assert_equal(edges[k].destination, u)
            assert_equal(edges[k].source, result.parents[u])
            total += edges[k].weight
            u = result.parents[u]
        assert_equal(total, result.distances[i])


def test_every_three_vertex_graph() raises:
    for code in range(19683):
        var x = code
        var edges = List[WeightedEdge]()
        for i in range(9):
            if x % 3:
                edges.append(WeightedEdge(i // 3, i % 3, Int64(x % 3 - 1)))
            x //= 3
        for s in range(3):
            _verify(3, edges, s, zero_one_bfs(3, edges, s))


def test_parallel_edges_zero_cycles_and_stale_entries() raises:
    var n = 257
    var edges = List[WeightedEdge]()
    for i in range(1, n):
        edges.append(WeightedEdge(0, i, 1))
        edges.append(WeightedEdge(i, i - 1, 0))
    edges.append(WeightedEdge(0, n - 1, 0))
    edges.append(WeightedEdge(0, n - 1, 0))
    var result = zero_one_bfs(n + 1, Span(edges), 0)
    _verify(n + 1, edges, 0, result)
    assert_equal(result.parent_edges[n - 1], len(edges) - 2)
    edges.clear()
    assert_equal(result.distances[1], Int64(0))
    assert_equal(result.distances[n], Int64(-1))


def test_long_path_and_invalid() raises:
    var edges = List[WeightedEdge]()
    for i in range(65536):
        edges.append(WeightedEdge(i, i + 1, Int64(i % 2)))
    var r = zero_one_bfs(65537, edges, 0)
    assert_equal(r.distances[65536], Int64(32768))
    for i in range(1, 65537):
        assert_equal(r.parent_edges[i], i - 1)
    for w in [Int64.min, -1, 2, Int64.max]:
        with assert_raises():
            _ = zero_one_bfs(2, [WeightedEdge(1, 1, w)], 0)
    with assert_raises():
        _ = zero_one_bfs(2, [WeightedEdge(-1, 1, 0)], 0)
    with assert_raises():
        _ = zero_one_bfs(0, [], 0)
    with assert_raises():
        _ = zero_one_bfs(2, [], 2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
