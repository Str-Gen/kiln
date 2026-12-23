from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import (
    WeightedEdge,
    DijkstraResult,
    dijkstra,
    dial_paths,
    BucketQueue,
)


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


def test_repeated_wrap_and_old_entries() raises:
    var n = 257
    for w in [0, 1, 2, 7, 63, 64, 65, 257]:
        var edges = List[WeightedEdge]()
        for i in range(n - 1):
            edges.append(WeightedEdge(i, i + 1, Int64(w)))
            edges.append(WeightedEdge(i, i + 1, Int64(max(0, w - 1))))
            edges.append(WeightedEdge(i + 1, i, 0))
        var result = dial_paths(n + 1, Span(edges), 0, w)
        _verify(n + 1, edges, 0, result)
        assert_equal(result.distances[n - 1], Int64((n - 1) * max(0, w - 1)))
        assert_equal(result.distances[n], Int64(-1))


def test_random_paths_and_disconnected_rows() raises:
    var s = UInt64(11001)
    for t in range(256):
        var n = 1 + t % 27
        var w = t % 33
        var edges = List[WeightedEdge]()
        for _ in range(3 * n):
            s = s * 6364136223846793005 + 1442695040888963407
            edges.append(
                WeightedEdge(
                    Int(s >> 32) % n, Int(s >> 16) % n, Int64(s % UInt64(w + 1))
                )
            )
        for i in range(n):
            _verify(n, edges, i, dial_paths(n, edges, i, w))


def test_limits() raises:
    var edges: List[WeightedEdge] = [WeightedEdge(0, 1, 0)]
    _verify(2, edges, 0, dial_paths(2, edges, 0, Int.max))
    with assert_raises():
        _ = dial_paths(2, edges, 0, -1)
    with assert_raises():
        _ = dial_paths(2, [WeightedEdge(1, 1, 6)], 0, 5)
    with assert_raises():
        _ = dial_paths(2, [WeightedEdge(1, 1, -1)], 0, 5)
    with assert_raises():
        _ = dial_paths(2, [WeightedEdge(0, 1, Int64.max)], 0, Int.max)
    with assert_raises():
        _ = dial_paths(0, [], 0, 1)
    with assert_raises():
        _ = dial_paths(1, edges, 0, 1)


def test_direct_bucket_removal() raises:
    var q = BucketQueue[Int](4098)
    q.push(1, 11)
    q.push(4097, 12)
    q.push(4097, 13)
    for i in [-1, 0, 64, 4098, Int.max]:
        with assert_raises():
            _ = q.pop_at(i)
    assert_equal(q.pop_at(4097).value, 12)
    assert_true(q.occupied(4097))
    assert_equal(q.peek_priority(), 1)
    assert_equal(q.pop_at(4097).value, 13)
    assert_false(q.occupied(4097))
    assert_equal(q.pop().value, 11)
    assert_equal(len(q), 0)
    with assert_raises():
        _ = q.occupied(-1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
