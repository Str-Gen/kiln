from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import WeightedEdge, johnson, floyd_warshall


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


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
