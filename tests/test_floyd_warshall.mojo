from std.testing import (
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
    TestSuite,
)
from datastructures import WeightedEdge, floyd_warshall


def check_model(n: Int, edges: List[WeightedEdge]) raises:
    # Independent synchronous edge-count DP, repeated for each source.
    var expected = List[Int64](length=n * n, fill=0)
    var reached = List[Bool](length=n * n, fill=False)
    var negative = False
    for source in range(n):
        var distances = List[Int64](length=n, fill=1000000)
        distances[source] = 0
        for round_index in range(n):
            var pending = distances.copy()
            var changed = False
            for edge in edges:
                if distances[edge.source] == 1000000:
                    continue
                var candidate = distances[edge.source] + edge.weight
                if candidate < pending[edge.destination]:
                    pending[edge.destination] = candidate
                    changed = True
            if round_index == n - 1 and changed:
                negative = True
            distances = pending^
        for target in range(n):
            var pair = source * n + target
            reached[pair] = distances[target] != 1000000
            if reached[pair]:
                expected[pair] = distances[target]
    var result = floyd_warshall(n, edges)
    assert_equal(result.vertex_count, n)
    assert_equal(result.has_negative_cycle, negative)
    if negative:
        assert_equal(len(result.distances), 0)
        assert_equal(len(result.reachable), 0)
        assert_equal(len(result.next_vertices), 0)
        assert_equal(len(result.next_edges), 0)
        with assert_raises():
            _ = result.distance(0, 0)
        with assert_raises():
            _ = result.path(0, 0)
        return
    for source in range(n):
        for target in range(n):
            var pair = source * n + target
            assert_equal(result.reachable[pair], reached[pair])
            assert_equal(result.distances[pair], expected[pair])
            var distance = result.distance(source, target)
            assert_equal(Bool(distance), reached[pair])
            var path = result.path(source, target)
            if not reached[pair]:
                assert_equal(len(path), 0)
                assert_equal(result.next_vertices[pair], -1)
                assert_equal(result.next_edges[pair], -1)
                continue
            assert_equal(distance.value(), expected[pair])
            assert_true(len(path) <= n)
            assert_equal(path[0], source)
            assert_equal(path[len(path) - 1], target)
            var total = Int64(0)
            var seen = List[Bool](length=n, fill=False)
            for position in range(len(path)):
                var u = path[position]
                assert_false(seen[u])
                seen[u] = True
                if position + 1 < len(path):
                    var index = result.next_edges[u * n + target]
                    assert_true(index >= 0 and index < len(edges))
                    assert_equal(edges[index].source, u)
                    assert_equal(edges[index].destination, path[position + 1])
                    total += edges[index].weight
            assert_equal(total, expected[pair])


def test_models() raises:
    var state = UInt64(20261005)
    for sample in range(240):
        var n = 1 + sample % 8
        var edges = List[WeightedEdge]()
        for _ in range(sample % 35):
            state = state * 6364136223846793005 + 1442695040888963407
            var u = Int((state >> 32) % UInt64(n))
            var v = Int((state >> 16) % UInt64(n))
            var weight = Int64(state % 17) - 8
            # Half the cases use potentials: signed edges, no negative cycles.
            if sample % 2 == 0:
                weight = Int64(state % 5) + Int64(v - u)
            edges.append(WeightedEdge(u, v, weight))
        check_model(n, edges)
    var classic: List[WeightedEdge] = [
        WeightedEdge(0, 1, 3),
        WeightedEdge(0, 2, 8),
        WeightedEdge(0, 4, -4),
        WeightedEdge(1, 3, 1),
        WeightedEdge(1, 4, 7),
        WeightedEdge(2, 1, 4),
        WeightedEdge(3, 0, 2),
        WeightedEdge(3, 2, -5),
        WeightedEdge(4, 3, 6),
    ]
    check_model(5, classic)
    var chain = List[WeightedEdge]()
    for i in range(31):
        chain.append(WeightedEdge(30 - i, 31 - i, -1))
    check_model(33, chain)
    check_model(0, List[WeightedEdge]())
    check_model(5, List[WeightedEdge]())


def test_validation() raises:
    var empty = List[WeightedEdge]()
    for n in [-1, Int.max, 1 << 32]:
        with assert_raises():
            _ = floyd_warshall(n, empty)
    for endpoint in [-1, 3]:
        var edges: List[WeightedEdge] = [WeightedEdge(endpoint, 0, 1)]
        with assert_raises():
            _ = floyd_warshall(3, edges)
        edges[0] = WeightedEdge(0, endpoint, 1)
        with assert_raises():
            _ = floyd_warshall(3, edges)
    var result = floyd_warshall(3, empty)
    for endpoint in [-1, 3]:
        with assert_raises():
            _ = result.distance(endpoint, 0)
        with assert_raises():
            _ = result.path(0, endpoint)
    var zero = floyd_warshall(0, empty)
    with assert_raises():
        _ = zero.path(0, 0)
    # Validation still precedes reporting a negative loop.
    var invalid: List[WeightedEdge] = [
        WeightedEdge(0, 0, -1),
        WeightedEdge(2, 0, 0),
    ]
    with assert_raises():
        _ = floyd_warshall(1, invalid)


def test_limits_and_cycle_precedence() raises:
    var edges: List[WeightedEdge] = [
        WeightedEdge(0, 1, Int64.max),
        WeightedEdge(1, 2, 1),
    ]
    with assert_raises():
        _ = floyd_warshall(3, edges)
    edges.append(WeightedEdge(0, 2, 7))
    var result = floyd_warshall(3, edges)
    assert_equal(result.distance(0, 1).value(), Int64.max)
    assert_equal(result.distance(0, 2).value(), 7)
    edges[0].weight = Int64.min
    edges[1].weight = -1
    with assert_raises():
        _ = floyd_warshall(3, edges)
    edges[1].weight = 0
    assert_equal(floyd_warshall(3, edges).distance(0, 2).value(), Int64.min)
    edges[1].weight = -1
    edges.append(WeightedEdge(3, 4, Int64.min))
    edges.append(WeightedEdge(4, 3, Int64.min))
    assert_true(floyd_warshall(5, edges).has_negative_cycle)
    var dense = List[WeightedEdge]()
    for i in range(80):
        for j in range(80):
            if i != j:
                dense.append(WeightedEdge(i, j, Int64.min))
    assert_true(floyd_warshall(80, dense).has_negative_cycle)


def test_ties_loops_and_snapshot() raises:
    var edges: List[WeightedEdge] = [
        WeightedEdge(0, 1, 2),
        WeightedEdge(0, 1, 2),
        WeightedEdge(1, 2, -1),
        WeightedEdge(0, 2, 1),
        WeightedEdge(2, 1, 1),
        WeightedEdge(0, 0, 5),
        WeightedEdge(1, 1, 0),
    ]
    check_model(4, edges)
    var result = floyd_warshall(4, edges)
    assert_equal(result.next_edges[1], 0)
    assert_equal(result.next_edges[2], 3)
    var copied = result.copy()
    var path = result.path(0, 2)
    result.distances[2] = 99
    result.next_vertices[2] = 3
    edges.clear()
    var moved = copied^
    assert_equal(moved.distance(0, 2).value(), 1)
    assert_equal(path[1], 2)
    var negative: List[WeightedEdge] = [WeightedEdge(0, 0, Int64.min)]
    assert_true(floyd_warshall(1, negative).has_negative_cycle)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
