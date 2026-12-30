from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import (
    CapacityEdge,
    WeightedEdge,
    global_min_cut,
    max_flow,
)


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


def _check_against_flows(n: Int, edges: List[WeightedEdge]) raises:
    # Every cut separates vertex 0 from some sink. Flow shares no code
    # with contraction and also certifies the returned partition.
    var arcs = List[CapacityEdge]()
    for e in edges:
        arcs.append(CapacityEdge(e.source, e.destination, e.weight))
        arcs.append(CapacityEdge(e.destination, e.source, e.weight))
    var best = Int64.max
    for sink in range(1, n):
        best = min(best, max_flow(n, arcs, 0, sink).value)
    var cut = global_min_cut(n, edges)
    assert_equal(cut.weight, best)
    assert_equal(len(cut.side), n)
    assert_true(True in cut.side and False in cut.side)
    var crossing = Int64(0)
    for e in edges:
        if cut.side[e.source] != cut.side[e.destination]:
            crossing += e.weight
    assert_equal(crossing, best)


def test_against_flows_on_larger_graphs() raises:
    var seed = UInt64(7301)
    for case_id in range(160):
        var n = 2 + case_id % 31
        var kind = case_id % 5
        var edges = List[WeightedEdge]()
        for v in range(n):
            for u in range(v):
                seed = seed * 6364136223846793005 + 1442695040888963407
                var word = Int(seed >> 33)
                var weight = Int64(word % 9)
                var keep = True
                if kind == 1:
                    # Sparse and often disconnected.
                    keep = (word >> 8) % n < 3
                elif kind == 2:
                    # Dense halves with a thin seam.
                    var crossing = (u < n // 2) != (v < n // 2)
                    keep = not crossing or (word >> 8) % 4 == 0
                    weight = 1 if crossing else weight + 5
                elif kind == 3:
                    # A cycle with heavy chords inside blocks of four.
                    keep = v == u + 1 or (u == 0 and v == n - 1)
                    if u // 4 == v // 4:
                        keep = True
                        weight += 20
                elif kind == 4:
                    # Unit weights tie almost every choice.
                    weight = 1
                    keep = (word >> 8) % 3 != 0
                if keep:
                    edges.append(WeightedEdge(u, v, weight))
                    if word % 5 == 0:
                        edges.append(WeightedEdge(v, u, weight // 2))
        _check_against_flows(n, edges)


def test_shapes_with_known_cuts() raises:
    # A long path contracts in one scan, a unit cycle one pair at a time.
    var path = List[WeightedEdge]()
    for v in range(20000):
        path.append(WeightedEdge(v, v + 1, Int64(3 if v == 12345 else 7)))
    var cut = global_min_cut(20001, path)
    assert_equal(cut.weight, 3)
    for v in range(20001):
        assert_equal(cut.side[v] == cut.side[0], v <= 12345)
    var cycle = List[WeightedEdge]()
    for v in range(400):
        cycle.append(WeightedEdge(v, (v + 1) % 400, 1))
    assert_equal(global_min_cut(400, cycle).weight, 2)
    cycle.append(WeightedEdge(0, 0, Int64.max))
    assert_equal(global_min_cut(401, cycle).weight, 0)
    assert_equal(global_min_cut(3, []).weight, 0)
    # All weight on the seam, none inside the sides.
    var seam = List[WeightedEdge]()
    for u in range(6):
        for v in range(6, 12):
            seam.append(WeightedEdge(u, v, Int64.max // 6))
    assert_equal(global_min_cut(12, seam).weight, 6 * (Int64.max // 6))


def test_rejected_inputs_and_determinism() raises:
    for n in [Int.min, -1, 0, 1]:
        with assert_raises():
            _ = global_min_cut(n, [])
    for bad in [Int.min, -1, 2, Int.max]:
        with assert_raises():
            _ = global_min_cut(2, [WeightedEdge(0, bad, 1)])
        with assert_raises():
            _ = global_min_cut(2, [WeightedEdge(bad, 0, 1)])
    with assert_raises():
        _ = global_min_cut(2, [WeightedEdge(1, 1, -1)])
    var edges: List[WeightedEdge] = [
        WeightedEdge(0, 1, 1),
        WeightedEdge(1, 2, 1),
        WeightedEdge(2, 3, 1),
        WeightedEdge(3, 0, 1),
    ]
    var first = global_min_cut(4, edges)
    assert_equal(first.side, global_min_cut(4, edges).side)
    edges.clear()
    assert_equal(first.weight, 2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
