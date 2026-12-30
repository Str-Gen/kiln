from std.testing import (
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
    TestSuite,
)
from datastructures import WeightedEdge, bellman_ford, dijkstra


def check_model(n: Int, edges: List[WeightedEdge]) raises:
    # Independent all-pairs Floyd-Warshall model for small signed weights.
    var infinity = Int64(1000000)
    var expected = List[Int64](length=n * n, fill=infinity)
    for v in range(n):
        expected[v * n + v] = 0
    for edge in edges:
        var index = edge.source * n + edge.destination
        expected[index] = min(expected[index], edge.weight)
    for k in range(n):
        for u in range(n):
            for v in range(n):
                if (
                    expected[u * n + k] != infinity
                    and expected[k * n + v] != infinity
                ):
                    expected[u * n + v] = min(
                        expected[u * n + v],
                        expected[u * n + k] + expected[k * n + v],
                    )
    for source in range(n):
        var negative_cycle = False
        for v in range(n):
            if expected[source * n + v] != infinity and expected[v * n + v] < 0:
                negative_cycle = True
        var result = bellman_ford(n, edges, source)
        assert_equal(result.has_negative_cycle, negative_cycle)
        if negative_cycle:
            assert_equal(len(result.distances), 0)
            assert_equal(len(result.reachable), 0)
            assert_equal(len(result.parents), 0)
            assert_equal(len(result.parent_edges), 0)
            with assert_raises():
                _ = result.path_to(source)
            continue
        for bad in [-1, n]:
            with assert_raises():
                _ = result.path_to(bad)
        assert_equal(len(result.distances), n)
        assert_equal(len(result.reachable), n)
        assert_equal(len(result.parents), n)
        assert_equal(len(result.parent_edges), n)
        for v in range(n):
            var reachable = expected[source * n + v] != infinity
            assert_equal(result.reachable[v], reachable)
            var path = result.path_to(v)
            assert_equal(len(path) > 0, reachable)
            if path:
                assert_equal(path[0], source)
                assert_equal(path[len(path) - 1], v)
            for i in range(1, len(path)):
                assert_equal(result.parents[path[i]], path[i - 1])
            assert_equal(
                result.distances[v],
                expected[source * n + v] if reachable else Int64(0),
            )
            if not reachable or v == source:
                assert_equal(result.parents[v], -1)
                assert_equal(result.parent_edges[v], -1)
                continue
            var current = v
            var total = Int64(0)
            var hops = 0
            while current != source:
                assert_true(hops < n)
                var index = result.parent_edges[current]
                assert_true(0 <= index < len(edges))
                assert_equal(edges[index].destination, current)
                assert_equal(edges[index].source, result.parents[current])
                total += edges[index].weight
                current = result.parents[current]
                hops += 1
            assert_equal(total, result.distances[v])


def test_exhaustive_signed_graphs() raises:
    # All 4^6 loop-free directed graphs on 3 vertices: absent/-2/0/+3.
    for code in range(4096):
        var state = code
        var edges = List[WeightedEdge]()
        for u in range(3):
            for v in range(3):
                if u == v:
                    continue
                var digit = state % 4
                state //= 4
                if digit:
                    var weight = Int64(
                        -2 if digit == 1 else (0 if digit == 2 else 3)
                    )
                    edges.append(WeightedEdge(u, v, weight))
        check_model(3, edges)


def test_seeded_multigraphs() raises:
    var state = UInt64(20261004)
    for sample in range(256):
        var n = 1 + sample % 9
        var edges = List[WeightedEdge]()
        for _ in range(sample % 31):
            state = state * 6364136223846793005 + 1442695040888963407
            edges.append(
                WeightedEdge(
                    Int((state >> 32) % UInt64(n)),
                    Int((state >> 16) % UInt64(n)),
                    Int64(state % 17) - 8,
                )
            )
        check_model(n, edges)


def test_invalid_and_empty() raises:
    var empty = List[WeightedEdge]()
    for n in [-1, 0, Int.max]:
        with assert_raises():
            _ = bellman_ford(n, empty, 0)
    for source in [-1, 3]:
        with assert_raises():
            _ = bellman_ford(3, empty, source)
    for endpoint in [-1, 3]:
        var edges: List[WeightedEdge] = [WeightedEdge(endpoint, 0, 1)]
        with assert_raises():
            _ = bellman_ford(3, edges, 0)
        edges[0] = WeightedEdge(0, endpoint, -1)
        with assert_raises():
            _ = bellman_ford(3, edges, 0)
    check_model(1, empty)
    check_model(5, empty)


def test_cycles_ties_and_ownership() raises:
    var edges: List[WeightedEdge] = [
        WeightedEdge(0, 1, -1),
        WeightedEdge(0, 1, -1),
        WeightedEdge(1, 2, 0),
        WeightedEdge(2, 1, 0),
        WeightedEdge(0, 0, 0),
        WeightedEdge(3, 3, -1),
    ]
    check_model(4, edges)
    var result = bellman_ford(4, edges, 0)
    assert_false(result.has_negative_cycle)
    assert_equal(result.parent_edges[1], 0)
    assert_equal(result.parent_edges[2], 2)
    assert_equal(result.distances[1], -1)
    var copied = result.copy()
    result.distances[1] = 50
    result.reachable[3] = True
    result.parents[1] = 2
    result.parent_edges[1] = 1
    assert_equal(edges[0].weight, -1)
    edges.clear()
    var moved = copied^
    assert_equal(moved.distances[1], -1)
    assert_false(moved.reachable[3])
    assert_equal(moved.parents[1], 0)
    assert_equal(moved.parent_edges[1], 0)
    edges.append(WeightedEdge(0, 0, -1))
    assert_true(bellman_ford(1, edges, 0).has_negative_cycle)


def test_exact_arithmetic_and_cycle_precedence() raises:
    var edges: List[WeightedEdge] = [
        WeightedEdge(0, 1, Int64.max),
        WeightedEdge(0, 2, Int64.min),
        WeightedEdge(1, 3, Int64.max),
        WeightedEdge(2, 3, -1),
        WeightedEdge(0, 3, 1),
    ]
    # A genuinely underflowing optimum must raise, even with a finite alternative.
    with assert_raises():
        _ = bellman_ford(4, edges, 0)
    edges[3].weight = 0
    var result = bellman_ford(4, edges, 0)
    assert_equal(result.distances[1], Int64.max)
    assert_equal(result.distances[2], Int64.min)
    assert_equal(result.distances[3], Int64.min)
    # Intermediate path underflows, then a negative cycle must still be reported.
    edges[3].weight = -1
    edges.append(WeightedEdge(3, 2, 0))
    assert_true(bellman_ford(4, edges, 0).has_negative_cycle)
    var overflow: List[WeightedEdge] = [
        WeightedEdge(0, 1, Int64.max),
        WeightedEdge(1, 2, 1),
    ]
    with assert_raises():
        _ = bellman_ford(3, overflow, 0)
    # A cycle on another reachable branch takes precedence over overflow.
    var branch = overflow.copy()
    branch.append(WeightedEdge(0, 3, 0))
    branch.append(WeightedEdge(3, 3, Int64.min))
    assert_true(bellman_ford(4, branch, 0).has_negative_cycle)
    # The same extreme cycle is ignored when it is unreachable.
    branch[2] = WeightedEdge(3, 3, Int64.max)
    branch.append(WeightedEdge(0, 2, 7))
    assert_false(bellman_ford(4, branch, 0).has_negative_cycle)
    overflow.append(WeightedEdge(0, 2, 7))
    assert_equal(bellman_ford(3, overflow, 0).distances[2], 7)
    # Cancellation at the last vertex cannot hide an out-of-range prefix vertex.
    var cancellation: List[WeightedEdge] = [
        WeightedEdge(0, 1, Int64.min),
        WeightedEdge(1, 2, -1),
        WeightedEdge(2, 3, Int64.max),
        WeightedEdge(0, 1, 0),
    ]
    with assert_raises():
        _ = bellman_ford(4, cancellation, 0)
    var loop: List[WeightedEdge] = [WeightedEdge(0, 0, Int64.min)]
    assert_true(bellman_ford(1, loop, 0).has_negative_cycle)


def test_reverse_path_and_nonnegative_agreement() raises:
    var edges = List[WeightedEdge]()
    # Reverse input order forces all V-1 rounds and exercises the final check.
    for i in range(255):
        var v = 255 - i
        edges.append(WeightedEdge(v - 1, v, 1))
    var result = bellman_ford(257, edges, 0)
    var reference = dijkstra(257, edges, 0)
    for v in range(256):
        assert_equal(result.distances[v], Int64(v))
        assert_equal(result.distances[v], reference.distances[v])
        assert_equal(result.parents[v], v - 1)
    assert_false(result.reachable[256])
    edges.append(WeightedEdge(255, 255, -1))
    assert_true(bellman_ford(257, edges, 0).has_negative_cycle)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
