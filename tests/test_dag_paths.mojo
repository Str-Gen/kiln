from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import (
    WeightedEdge,
    dag_paths,
    bellman_ford,
    dag_shortest_paths,
)


def walk(edges: List[WeightedEdge], u: Int, v: Int) -> Int64:
    if u == v:
        return 0
    var best = Int64.max
    for e in edges:
        if e.source == u:
            var t = walk(edges, e.destination, v)
            if t != Int64.max:
                best = min(best, e.weight + t)
    return best


def test_all() raises:
    for code in range(729):
        var edges = List[WeightedEdge]()
        var a = code
        for u in range(4):
            for v in range(u + 1, 4):
                if a % 3:
                    edges.append(WeightedEdge(u, v, Int64(5 * (a % 3) - 7)))
                a //= 3
        for s in range(4):
            var r = dag_paths(4, edges, s)
            var b = bellman_ford(4, edges, s)
            var named = dag_shortest_paths(4, edges, s)
            assert_equal(named.distances, r.distances)
            assert_equal(named.reachable, r.reachable)
            assert_equal(named.parent_edges, r.parent_edges)
            assert_equal(r.reachable, b.reachable)
            assert_equal(r.distances, b.distances)
            for v in range(4):
                var want = walk(edges, s, v)
                assert_equal(r.reachable[v], want != Int64.max)
                if r.reachable[v]:
                    assert_equal(want, r.distances[v])
                    var x = v
                    var total = Int64(0)
                    while x != s:
                        ref edge = edges[r.parent_edges[x]]
                        assert_equal(edge.destination, x)
                        assert_equal(edge.source, r.parents[x])
                        total += edge.weight
                        x = edge.source
                    assert_equal(total, want)
                    var path = r.path_to(v)
                    assert_equal(path[0], s)
                    for i in range(1, len(path)):
                        assert_equal(r.parents[path[i]], path[i - 1])
                    assert_equal(path[len(path) - 1], v)


def test_limits() raises:
    with assert_raises():
        _ = dag_paths(0, [], 0)
    with assert_raises():
        _ = dag_paths(2, [WeightedEdge(1, 1, 1)], 0)
    with assert_raises():
        _ = dag_paths(2, [WeightedEdge(0, 2, 0)], 0)
    for x in [Int64.max, Int64.min]:
        var e: List[WeightedEdge] = [
            WeightedEdge(0, 1, x),
            WeightedEdge(1, 2, x),
        ]
        with assert_raises():
            _ = dag_paths(3, e, 0)
    var edges: List[WeightedEdge] = [
        WeightedEdge(2, 1, Int64.max),
        WeightedEdge(1, 0, 1),
        WeightedEdge(2, 0, 6),
        WeightedEdge(2, 0, 3),
    ]
    var r = dag_paths(3, edges, 2)
    assert_equal(r.distances[0], 3)
    assert_equal(r.parent_edges[0], 3)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
