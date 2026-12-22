from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import WeightedEdge, global_min_cut


def test_cuts() raises:
    for mask in range(1024):
        var edges = List[WeightedEdge]()
        var bit = 1
        for v in range(5):
            for u in range(v):
                if mask & bit:
                    edges.append(WeightedEdge(u, v, Int64((u + 2 * v) % 5)))
                bit *= 2
        var best = 100
        for s in range(1, 16):
            var cost = 0
            for e in edges:
                if ((s >> e.source) ^ (s >> e.destination)) & 1:
                    cost += Int(e.weight)
            best = min(best, cost)
        var a = global_min_cut(5, edges)
        var size = 0
        for x in a.side:
            size += Int(x)
        assert_true(0 < size < 5)
        var check = 0
        for e in edges:
            if a.side[e.source] != a.side[e.destination]:
                check += Int(e.weight)
        assert_equal(check, best)
        assert_equal(Int(a.weight), best)
    with assert_raises():
        _ = global_min_cut(1, [])
    with assert_raises():
        _ = global_min_cut(2, [WeightedEdge(0, 1, -1)])
    with assert_raises():
        _ = global_min_cut(
            2, [WeightedEdge(0, 1, Int64.max), WeightedEdge(1, 0, 1)]
        )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
