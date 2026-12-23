from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import (
    WeightedEdge,
    WeightedPath,
    dijkstra,
    bidirectional_dijkstra,
)

comptime W = SIMD[DType.int128, 1]


def _verify(
    n: Int, edges: List[WeightedEdge], s: Int, t: Int, path: WeightedPath
) raises:
    assert_equal(len(path.vertices), len(path.edge_ids) + 1)
    assert_equal(path.vertices[0], s)
    assert_equal(path.vertices[len(path.vertices) - 1], t)
    var seen = List[Bool](length=n, fill=False)
    var sum = W(0)
    for i in range(len(path.vertices)):
        var v = path.vertices[i]
        assert_true(v >= 0 and v < n)
        assert_false(seen[v])
        seen[v] = True
        if i:
            var id = path.edge_ids[i - 1]
            assert_true(id >= 0 and id < len(edges))
            assert_equal(edges[id].source, path.vertices[i - 1])
            assert_equal(edges[id].destination, v)
            sum += W(edges[id].weight)
    assert_equal(sum, path.weight)


def _all(n: Int, edges: List[WeightedEdge]) raises:
    for s in range(n):
        var model = dijkstra(n, edges, s)
        for t in range(n):
            var answer = bidirectional_dijkstra(n, edges, s, t)
            assert_equal(Bool(answer), model.distances[t] >= 0)
            if answer:
                _verify(n, edges, s, t, answer.value())
                assert_equal(answer.value().weight, W(model.distances[t]))


def test_small_asymmetric_graphs() raises:
    var s = UInt64(11101)
    for t in range(384):
        var n = 1 + t % 11
        var edges = List[WeightedEdge]()
        for _ in range(t % (4 * n + 1)):
            s = s * 6364136223846793005 + 1442695040888963407
            edges.append(
                WeightedEdge(Int(s >> 32) % n, Int(s >> 16) % n, Int64(s % 7))
            )
        _all(n, edges)


def test_meeting_before_optimum_and_zero_cycles() raises:
    _all(
        6,
        [
            WeightedEdge(0, 4, 50),
            WeightedEdge(1, 4, 100),
            WeightedEdge(0, 1, 1),
            WeightedEdge(0, 2, 6),
            WeightedEdge(2, 3, 7),
            WeightedEdge(3, 4, 1),
            WeightedEdge(2, 3, 3),
            WeightedEdge(3, 0, 0),
        ],
    )
    var edges = List[WeightedEdge]()
    for i in range(8):
        for j in range(8):
            edges.append(WeightedEdge(i, j, 0))
    _all(9, edges)
    _all(7, [])


def test_exact_wide_paths_and_invalid() raises:
    var edges: List[WeightedEdge] = [
        WeightedEdge(1, 2, Int64.max),
        WeightedEdge(0, 1, Int64.max),
    ]
    var path = bidirectional_dijkstra(3, edges, 0, 2)
    _verify(3, edges, 0, 2, path.value())
    edges.clear()
    assert_equal(path.value().weight, W(Int64.max) * 2)
    for i in [Int.min, -1, 3, Int.max]:
        with assert_raises():
            _ = bidirectional_dijkstra(3, [], 0, i)
        with assert_raises():
            _ = bidirectional_dijkstra(3, [], i, 0)
    with assert_raises():
        _ = bidirectional_dijkstra(0, [], 0, 0)
    with assert_raises():
        _ = bidirectional_dijkstra(2, [WeightedEdge(1, 0, -1)], 0, 0)
    with assert_raises():
        _ = bidirectional_dijkstra(2, [WeightedEdge(0, 2, 0)], 0, 1)


def test_long_path() raises:
    var edges = List[WeightedEdge]()
    for i in range(32768):
        edges.append(WeightedEdge(i, i + 1, 1))
    var path = bidirectional_dijkstra(32769, edges, 0, 32768)
    _verify(32769, edges, 0, 32768, path.value())
    assert_equal(path.value().weight, W(32768))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
