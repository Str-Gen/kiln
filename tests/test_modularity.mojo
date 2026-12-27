from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import CommunityGraph, CommunityError, WeightedEdge


def _pairs(n: Int, edges: List[WeightedEdge], groups: List[Int]) -> Float64:
    var a = List[Float64](length=n * n, fill=0)
    var degree = List[Float64](length=n, fill=0)
    var total = Float64(0)
    for e in edges:
        var w = Float64(e.weight)
        a[n * e.source + e.destination] += w
        a[n * e.destination + e.source] += w
        total += 2 * w
    if not total:
        return 0
    var score = Float64(0)
    for i in range(n):
        for j in range(n):
            degree[i] += a[n * i + j]
    for i in range(n):
        for j in range(n):
            if groups[i] == groups[j]:
                score += a[i * n + j] - degree[i] * degree[j] / total
    return score / total


def test_ordered_pair_oracle() raises:
    var s = UInt64(12345)
    for n in range(1, 18):
        for _ in range(32):
            var edges = List[WeightedEdge]()
            var labels = List[Int]()
            for i in range(n):
                s = s * 6364136223846793005 + 1442695040888963407
                labels.append(Int((s >> 26) % UInt64(n)))
                for _ in range(3):
                    s = s * 6364136223846793005 + 1442695040888963407
                    edges.append(
                        WeightedEdge(
                            i, Int((s >> 32) % UInt64(n)), Int64(s % 13)
                        )
                    )
            var g = CommunityGraph(n, edges)
            assert_true(
                abs(g.modularity(labels) - _pairs(n, edges, labels)) < 1e-13
            )


def test_self_loops_parallel_edges_and_ownership() raises:
    var edges: List[WeightedEdge] = [
        WeightedEdge(0, 1, 3),
        WeightedEdge(1, 0, 1),
        WeightedEdge(2, 2, 4),
        WeightedEdge(3, 0, 0),
    ]
    var graph = CommunityGraph(4, edges)
    edges[0].weight = 6
    edges.clear()
    assert_equal(graph.vertex_count(), 4)
    assert_equal(graph.edge_count(), 3)
    assert_equal(graph.total_weight(), Int64(8))
    assert_equal(graph.strength(0), Int64(4))
    assert_equal(graph.strength(2), Int64(8))
    assert_equal(graph.strength(3), Int64(0))
    assert_equal(graph.edges()[0].weight, Int64(3))
    var labels = [2, 2, 0, 3]
    assert_equal(graph.modularity(labels), 0.5)
    var all = [0, 0, 0, 0]
    assert_equal(graph.modularity(all), 0.0)


def test_zero_mass_and_boundaries() raises:
    var edges = List[WeightedEdge]()
    var empty = List[Int]()
    assert_equal(CommunityGraph(0, edges).modularity(empty), 0.0)
    var labels = [1, 0]
    assert_equal(CommunityGraph(2, edges).modularity(labels), 0.0)
    edges.append(WeightedEdge(0, 1, Int64.max // 2))
    var graph = CommunityGraph(2, edges)
    assert_equal(graph.modularity(labels), -0.5)
    edges.append(WeightedEdge(0, 0, 1))
    with assert_raises(error=CommunityError.weight_overflow):
        _ = CommunityGraph(2, edges)
    with assert_raises(error=CommunityError.invalid_size):
        _ = CommunityGraph(Int.max, edges)
    with assert_raises(error=CommunityError.invalid_size):
        _ = CommunityGraph(-1, edges)
    edges[0] = WeightedEdge(0, 1, -1)
    with assert_raises(error=CommunityError.negative_weight):
        _ = CommunityGraph(2, edges)
    edges[0] = WeightedEdge(0, 2, 0)
    with assert_raises(error=CommunityError.invalid_vertex):
        _ = CommunityGraph(2, edges)
    with assert_raises(error=CommunityError.invalid_vertex):
        _ = graph.strength(-1)
    with assert_raises(error=CommunityError.invalid_partition):
        _ = graph.modularity(empty)
    labels[1] = 2
    with assert_raises(error=CommunityError.invalid_partition):
        _ = graph.modularity(labels)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
