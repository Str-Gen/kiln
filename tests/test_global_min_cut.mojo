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


def test_parallel_and_wide_cuts() raises:
    comptime Wide = SIMD[DType.int128, 1]
    var seed = UInt64(2901)
    for case_id in range(1200):
        var n = 2 + case_id % 6
        var edges = List[WeightedEdge]()
        for i in range(case_id % 23):
            seed = seed * 6364136223846793005 + 1442695040888963407
            var u = Int((seed >> 32) % UInt64(n))
            var v = Int((seed >> 21) % UInt64(n))
            var weight = Int64(seed % 10)
            if i % 4 == 0:
                weight = Int64.max
            edges.append(WeightedEdge(u, v, weight))
        var best = Wide.max
        for mask in range(1, 1 << (n - 1)):
            var cost = Wide(0)
            for e in edges:
                if ((mask >> e.source) ^ (mask >> e.destination)) & 1:
                    cost += Wide(e.weight)
            best = min(best, cost)
        if best > Wide(Int64.max):
            with assert_raises():
                _ = global_min_cut(n, edges)
            continue
        var cut = global_min_cut(n, edges)
        assert_equal(len(cut.side), n)
        assert_true(True in cut.side and False in cut.side)
        var sum = Wide(0)
        for e in edges:
            if cut.side[e.source] != cut.side[e.destination]:
                sum += Wide(e.weight)
        assert_true(sum == best and Wide(cut.weight) == best)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
