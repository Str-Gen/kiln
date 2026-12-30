from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import (
    WeightedEdge,
    johnson,
    floyd_warshall,
    IndexedDijkstraQueue,
)


def test_paths() raises:
    for n in range(16):
        var edges = List[WeightedEdge]()
        for u in range(n):
            for v in range(n):
                if (u * 13 + v * 7 + n) % 5 < 2:
                    edges.append(WeightedEdge(u, v, Int64((u * v) % 3 + v - u)))
        var a = johnson(n, edges)
        var b = floyd_warshall(n, edges)
        assert_equal(a.reachable, b.reachable)
        assert_equal(a.distances, b.distances)
        for u in range(n):
            for v in range(n):
                if not a.reachable[u * n + v]:
                    continue
                var x = u
                var cost = Int64(0)
                for _ in range(n):
                    if x == v:
                        break
                    var e = edges[a.next_edges[x * n + v]].copy()
                    assert_equal(e.source, x)
                    cost += e.weight
                    x = e.destination
                assert_equal(x, v)
                assert_equal(cost, a.distances[u * n + v])
    assert_true(
        johnson(
            4, [WeightedEdge(2, 3, -2), WeightedEdge(3, 2, 1)]
        ).has_negative_cycle
    )
    var a = johnson(
        3, [WeightedEdge(0, 1, Int64.min), WeightedEdge(2, 1, Int64.max)]
    )
    assert_equal(a.distances[7], Int64.max)
    with assert_raises():
        _ = johnson(3, [WeightedEdge(0, 1, Int64.max), WeightedEdge(1, 2, 1)])


def _walk(
    edges: List[WeightedEdge],
    source: Int,
    u: Int,
    seen: Int,
    cost: Int,
    mut best: List[Int],
) -> Bool:
    best[u] = min(best[u], cost)
    for e in edges:
        if e.source != u:
            continue
        var v = e.destination
        var next_cost = cost + Int(e.weight)
        if v == source and next_cost < 0:
            return True
        if not (seen & (1 << v)) and _walk(
            edges, source, v, seen | (1 << v), next_cost, best
        ):
            return True
    return False


def test_signed_witnesses() raises:
    # Every signed directed triangle with one isolate. Exhaust simple paths
    # and cycles before examining the reported next-hop trees.
    var state = UInt64(2401)
    for code in range(4096):
        var order: List[Int] = [0, 1, 2, 3]
        for i in range(3, 0, -1):
            state = state * 6364136223846793005 + 1442695040888963407
            order.swap_elements(i, Int((state >> 32) % UInt64(i + 1)))
        var edges = List[WeightedEdge]()
        var x = code
        for u in range(3):
            for v in range(3):
                if u == v:
                    continue
                var choice = x % 4
                x //= 4
                if choice:
                    var w = -2 if choice == 1 else 0 if choice == 2 else 3
                    edges.append(WeightedEdge(order[u], order[v], Int64(w)))
                    if code % 7 == 0:
                        edges.append(
                            WeightedEdge(order[u], order[v], Int64(w + 1))
                        )
        for i in range(len(edges) - 1, 0, -1):
            state = state * 6364136223846793005 + 1442695040888963407
            edges.swap_elements(i, Int((state >> 32) % UInt64(i + 1)))
        var expected = List[List[Int]]()
        var negative = False
        for s in range(4):
            var row = List[Int](length=4, fill=99)
            if _walk(edges, s, s, 1 << s, 0, row):
                negative = True
            expected.append(row^)
        var result = johnson(4, edges)
        assert_equal(result.has_negative_cycle, negative)
        if negative:
            assert_equal(
                len(result.distances)
                + len(result.reachable)
                + len(result.next_vertices)
                + len(result.next_edges),
                0,
            )
            continue
        for s in range(4):
            for t in range(4):
                var p = s * 4 + t
                var reached = expected[s][t] < 99
                assert_equal(result.reachable[p], reached)
                if not reached or s == t:
                    assert_equal(result.next_edges[p], -1)
                    assert_equal(result.next_vertices[p], -1)
                if not reached:
                    assert_equal(len(result.path(s, t)), 0)
                    assert_equal(result.distances[p], Int64(0))
                    continue
                var vertices: List[Int] = [s]
                var cost = 0
                var u = s
                while u != t:
                    var i = result.next_edges[4 * u + t]
                    assert_true(0 <= i < len(edges))
                    ref e = edges[i]
                    assert_equal(e.source, u)
                    assert_equal(e.destination, result.next_vertices[4 * u + t])
                    assert_false(e.destination in vertices)
                    vertices.append(e.destination)
                    cost += Int(e.weight)
                    u = e.destination
                assert_equal(cost, expected[s][t])
                assert_equal(result.distances[p], Int64(cost))
                assert_equal(result.path(s, t), vertices)


def test_negative_cycle_precedes_overflow() raises:
    var arcs: List[WeightedEdge] = [
        WeightedEdge(0, 1, Int64.min),
        WeightedEdge(1, 2, -1),
    ]
    with assert_raises():
        _ = johnson(4, arcs)
    arcs.append(WeightedEdge(3, 3, -1))
    var r = johnson(4, arcs)
    assert_true(r.has_negative_cycle)
    with assert_raises():
        _ = r.distance(0, 1)
    with assert_raises():
        _ = johnson(Int.max, [])


def _shaped(shape: Int, n: Int) -> List[WeightedEdge]:
    # Shape zero is a random multigraph with zero weights. Shape one makes
    # each spine vertex decrease every later key, the binary heap's worst case.
    var edges = List[WeightedEdge]()
    if shape:
        for u in range(n):
            if u + 1 < n:
                edges.append(WeightedEdge(u, u + 1, 1))
            for v in range(n - 1, u + 1, -1):
                edges.append(
                    WeightedEdge(u, v, Int64(3 * n * n - 2 * n * u - v))
                )
        return edges^
    var state = UInt64(n + 977)
    for _ in range(4 * n):
        state = state * 6364136223846793005 + 1442695040888963407
        var u = Int((state >> 33) % UInt64(n))
        var v = Int((state >> 17) % UInt64(n))
        edges.append(WeightedEdge(u, v, Int64((state >> 48) % 6)))
    return edges^


def test_queue_choice_keeps_paths() raises:
    for shape in range(2):
        for n in [1, 2, 3, 17, 40]:
            var edges = _shaped(shape, n)
            # Potential differences add negative arcs but no negative cycle.
            for i in range(len(edges)):
                ref e = edges[i]
                e.weight += Int64(e.source * 7 % 5 - e.destination * 7 % 5)
            var a = johnson(n, edges)
            var b = johnson[IndexedDijkstraQueue](n, edges)
            assert_equal(a.distances, b.distances)
            assert_equal(a.reachable, b.reachable)
            assert_equal(a.next_vertices, b.next_vertices)
            assert_equal(a.next_edges, b.next_edges)
            assert_equal(a.distances, floyd_warshall(n, edges).distances)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
