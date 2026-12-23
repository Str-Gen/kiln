from std.sys import size_of
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import AdjacencyListGraph, CSRGraph

comptime Arc = Tuple[Int, Int]


def _check(n: Int, arcs: List[Arc]) raises:
    var model = List[List[Int]]()
    var original = AdjacencyListGraph(n)
    for _ in range(n):
        model.append(List[Int]())
    for pair in arcs:
        model[pair[0]].append(pair[1])
        original.add_edge(pair[0], pair[1])
    var via_rows = original.to_csr()
    var packed = CSRGraph(n, arcs)
    assert_equal(packed.vertex_count(), n)
    assert_equal(packed.edge_count(), len(arcs))
    assert_equal(packed._offsets.capacity(), n + 1)
    assert_equal(packed._destinations.capacity(), len(arcs))
    assert_equal(packed._offsets, via_rows._offsets)
    assert_equal(packed._destinations, via_rows._destinations)
    var total = 0
    for v in range(n):
        assert_equal(packed._offsets[v], total)
        assert_equal(packed.out_degree(v), len(model[v]))
        for i in range(len(model[v])):
            assert_equal(packed.neighbor_at(v, i), model[v][i])
        total += len(model[v])
    assert_equal(packed._offsets[n], total)


def test_all_short_logs() raises:
    for n in range(4):
        var limit = 1
        for length in range(5):
            for code in range(limit):
                var arcs = List[Arc]()
                var rest = code
                for _ in range(length):
                    var u = rest % n
                    rest //= n
                    var v = rest % n
                    rest //= n
                    arcs.append((u, v))
                _check(n, arcs)
            limit *= n * n


def test_skew_isolates_and_detached_rows() raises:
    var s = UInt64(2501)
    var arcs = List[Arc](capacity=131072)
    for i in range(65537):
        s = s * 6364136223846793005 + 1442695040888963407
        var x = Int(s >> 32)
        arcs.append((x % 59 if i % 16 == 0 else 248, (x >> 12) % 249))
    _check(257, arcs)
    var packed = CSRGraph(257, arcs)
    var first = arcs[0]
    arcs[0] = (-1, -1)
    arcs.clear()
    assert_equal(packed.neighbor_at(first[0], 0), first[1])
    assert_equal(packed.edge_count(), 65537)


def test_preflight_invalid_last_pair_and_sizes() raises:
    for n in [Int.min, -1, Int.max // size_of[List[Int]]() + 1, Int.max]:
        with assert_raises():
            _ = CSRGraph(n, [])
    with assert_raises():
        _ = CSRGraph(0, [(0, 0)])
    for bad in [Int.min, -1, 3, Int.max]:
        var arcs: List[Arc] = [(0, 1), (2, 2), (bad, 0)]
        var saved = arcs.copy()
        with assert_raises():
            _ = CSRGraph(3, arcs)
        assert_equal(arcs, saved)
        arcs[2] = (1, bad)
        with assert_raises():
            _ = CSRGraph(3, arcs)
    with assert_raises():
        _ = CSRGraph(Int.max // size_of[List[Int]](), [(0, 0), (0, -1)])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
