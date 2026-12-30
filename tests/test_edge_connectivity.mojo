from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    UndirectedEdge,
    edge_connectivity,
    CapacityEdge,
    WeightedEdge,
    global_min_cut,
    max_flow,
)

comptime E = UndirectedEdge


def _reach(n: Int, edges: List[E], removed: Int) -> Int:
    var reached = 1
    var old = 0
    while reached != old:
        old = reached
        for i in range(len(edges)):
            if not (removed & (1 << i)):
                var pair = (1 << edges[i].u) | (1 << edges[i].v)
                if pair & reached:
                    reached |= pair
    return reached


def _check(n: Int, edges: List[E]) raises:
    var best = len(edges)
    var full = (1 << n) - 1
    for mask in range(1 << len(edges)):
        if _reach(n, edges, mask) != full:
            var count = 0
            for i in range(len(edges)):
                count += (mask >> i) & 1
            best = min(best, count)
    var cut = edge_connectivity(n, edges)
    assert_equal(len(cut), best)
    assert_equal(len(cut.side), n)
    assert_true(cut.side[0])
    var deleted = 0
    var ids = List[Int]()
    for i in range(len(edges)):
        if cut.side[edges[i].u] != cut.side[edges[i].v]:
            ids.append(i)
            deleted |= 1 << i
    assert_equal(cut.edge_indices, ids)
    var after = _reach(n, edges, deleted)
    assert_true(after != full)
    for u in range(n):
        assert_equal(cut.side[u], (after & (1 << u)) != 0)
    for id in ids:
        assert_equal(_reach(n, edges, deleted ^ (1 << id)), full)


def test_all_edge_deletions() raises:
    for code in range(729):
        var x = code
        var e = List[E]()
        for i in range(4):
            for j in range(i):
                for k in range(x % 3):
                    e.append(E(i, j) if k else E(j, i))
                x //= 3
        _check(4, e)
    for mask in range(1024):
        var e = List[E]()
        var bit = 0
        for i in range(5):
            for j in range(i):
                if mask & (1 << bit):
                    e.append(E(i, j))
                bit += 1
        _check(5, e)
    _check(3, [E(1, 1), E(0, 1), E(1, 0), E(1, 2), E(1, 2), E(1, 2), E(2, 2)])


def test_nonsingleton_cuts_and_parallel_copies() raises:
    for width in range(1, 6):
        var e = List[E]()
        for group in [0, 7]:
            for i in range(group, group + 7):
                e.append(E(i, i))
                for j in range(group, i):
                    e.append(E(i, j))
        var ids = List[Int]()
        for i in range(width):
            ids.append(len(e))
            e.append(E(2, 9) if i % 2 else E(9, 2))
        var cut = edge_connectivity(14, e)
        assert_equal(cut.edge_indices, ids)
        for i in range(14):
            assert_equal(cut.side[i], i < 7)
        e.reverse()
        var again = edge_connectivity(14, e)
        assert_equal(again.side, cut.side)
        var snapshot = again.copy()
        e.clear()
        again.side.clear()
        for i in range(width):
            assert_equal(snapshot.edge_indices[i], i)
    var two = List[E]()
    for _ in range(16384):
        two.append(E(1, 0))
    assert_equal(len(edge_connectivity(2, two)), len(two))


def test_long_cycle_and_degenerate_cases() raises:
    var n = 32768
    var e = List[E]()
    for i in range(n):
        e.append(E(i, (i + 1) % n))
    assert_equal(len(edge_connectivity(n, e)), 2)
    _ = e.pop()
    assert_equal(len(edge_connectivity(n, e)), 1)
    var gap = edge_connectivity(n + 1, e)
    assert_equal(len(gap), 0)
    assert_true(not gap.side[n])
    assert_equal(len(edge_connectivity(0, []).side), 0)
    assert_equal(edge_connectivity(1, [E(0, 0)]).side, [True])
    _check(4, [])
    for bad in [Int.min, -1, Int.max]:
        with assert_raises():
            _ = edge_connectivity(bad, [])
        with assert_raises():
            _ = edge_connectivity(2, [E(1, bad)])
    with assert_raises():
        _ = edge_connectivity(2, [E(2, 0)])


def test_sparse_cuts_against_dense_contractions() raises:
    var seed = UInt64(4301)
    for it in range(192):
        var n = 2 + it % 32
        var edges = List[E]()
        var weighted = List[WeightedEdge]()
        for i in range(n * 5):
            seed = seed * 6364136223846793005 + 1442695040888963407
            var u = i % n
            var v = (u + 1) % n if i < n else Int(seed >> 32) % n
            edges.append(E(u, v))
            weighted.append(WeightedEdge(u, v, 1))
        var sparse = edge_connectivity(n, edges)
        var dense = global_min_cut(n, weighted)
        assert_equal(Int64(len(sparse)), dense.weight)
        var indices = List[Int]()
        assert_true(sparse.side[0])
        for i in range(len(edges)):
            if sparse.side[edges[i].u] != sparse.side[edges[i].v]:
                indices.append(i)
        assert_equal(sparse.edge_indices, indices)


def _check_against_flows(n: Int, edges: List[E]) raises:
    # Unit-capacity flows share no code with contraction. Every cut
    # separates vertex zero from some sink.
    var arcs = List[CapacityEdge]()
    for e in edges:
        arcs.append(CapacityEdge(e.u, e.v, 1))
        arcs.append(CapacityEdge(e.v, e.u, 1))
    var best = Int64.max
    for sink in range(1, n):
        best = min(best, max_flow(n, arcs, 0, sink).value)
    var cut = edge_connectivity(n, edges)
    assert_equal(Int64(len(cut)), best)
    assert_equal(len(cut.side), n)
    assert_true(cut.side[0] and False in cut.side)
    var crossing = List[Int]()
    for i in range(len(edges)):
        if cut.side[edges[i].u] != cut.side[edges[i].v]:
            crossing.append(i)
    assert_equal(cut.edge_indices, crossing)


def test_against_unit_flows() raises:
    var seed = UInt64(7302)
    for it in range(150):
        var n = 4 + it % 29
        var edges = List[E]()
        var kind = it % 3
        for i in range(n * (3 + it % 4)):
            seed = seed * 6364136223846793005 + 1442695040888963407
            var word = Int(seed >> 33)
            var u = i % n
            var v = (word >> 4) % n
            if i < 2 * n:
                # A doubled cycle avoids degree and bridge shortcuts.
                v = (u + 1) % n
            elif kind == 1:
                # Mostly edges inside two halves.
                if word % 8:
                    v = v // 2 * 2 + u % 2
                    v = v if v < n else u
            elif kind == 2 and word % 3:
                # Heavy multiplicities on a few pairs.
                v = (u + 2) % n
            edges.append(E(u, v))
        _check_against_flows(n, edges)


def test_doubled_cycle_of_cliques() raises:
    # Degree five everywhere, but four links detach any run of cliques.
    var edges = List[E]()
    var groups = 60
    for g in range(groups):
        for i in range(6):
            for j in range(i):
                edges.append(E(6 * g + i, 6 * g + j))
        for i in range(2):
            edges.append(E(6 * g + i, 6 * ((g + 1) % groups) + i + 2))
    var cut = edge_connectivity(6 * groups, edges)
    assert_equal(len(cut), 4)
    for g in range(groups):
        for i in range(6):
            assert_equal(cut.side[6 * g + i], cut.side[6 * g])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
