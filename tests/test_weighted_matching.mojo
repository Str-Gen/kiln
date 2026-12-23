from std.testing import (
    TestSuite,
    assert_true,
    assert_false,
    assert_equal,
    assert_raises,
)
from datastructures import (
    WeightedEdge,
    UndirectedEdge,
    weighted_matching,
    general_matching,
)

comptime E = WeightedEdge
comptime W = SIMD[DType.int128, 1]


def _enumerate(
    edges: List[E],
    start: Int,
    used: Int,
    total: W,
    full: Int,
    mut best: W,
    mut perfect: W,
):
    # Enumerate independent edge sets in original ID order. Keep loops
    # and parallel copies in the oracle's input, without reducing pairs.
    best = max(best, total)
    if used == full:
        perfect = max(perfect, total)
        return
    for i in range(start, len(edges)):
        ref e = edges[i]
        var bits = (1 << e.source) | (1 << e.destination)
        if e.source != e.destination and not (used & bits):
            _enumerate(
                edges,
                i + 1,
                used | bits,
                total + W(e.weight),
                full,
                best,
                perfect,
            )


def _check(n: Int, edges: List[E]) raises:
    var best = W(0)
    var perfect = W.min
    _enumerate(edges, 0, 0, 0, (1 << n) - 1, best, perfect)
    for required in [False, True]:
        var want = perfect if required else best
        var result = weighted_matching(n, edges, require_perfect=required)
        assert_equal(result.feasible, want != W.min)
        assert_equal(len(result.mate), n)
        assert_equal(len(result.edge_ids), n)
        assert_equal(result.total_weight, want if result.feasible else W(0))
        var weight = W(0)
        for u in range(n):
            var v = result.mate[u]
            var i = result.edge_ids[u]
            if v < 0:
                assert_equal(v, -1)
                assert_equal(i, -1)
                assert_false(result.feasible and required)
                continue
            assert_true(result.feasible and v < n and u != v)
            assert_equal(result.mate[v], u)
            assert_true(0 <= i < len(edges))
            assert_equal(result.edge_ids[v], i)
            ref e = edges[i]
            assert_true(
                (e.source == u and e.destination == v)
                or (e.source == v and e.destination == u)
            )
            if u < v:
                weight += W(e.weight)
        assert_equal(weight, result.total_weight)


def test_all_signed_four_vertex_graphs() raises:
    _check(0, [])
    for code in range(4096):
        var x = code
        var edges = List[E]()
        for v in range(4):
            for u in range(v):
                if x % 4:
                    edges.append(E(u, v, Int64(x % 4 - 2)))
                x //= 4
        _check(4, edges)


def test_multigraphs_and_cardinality() raises:
    var state = UInt64(6101)
    for trial in range(768):
        var n = 1 + trial % 10
        var edges = List[E]()
        var unit = List[E]()
        var plain = List[UndirectedEdge]()
        for _ in range(trial % 17):
            state = state * 6364136223846793005 + 1442695040888963407
            var word = Int(state >> 32)
            var u = word % n
            var v = (word >> 10) % n
            edges.append(E(u, v, Int64((word >> 20) % 15 - 7)))
            plain.append(UndirectedEdge(u, v))
            unit.append(E(u, v, 1))
        _check(n, edges)
        var mate = general_matching(n, plain)
        var count = 0
        for u in range(n):
            count += Int(mate[u] > u)
        assert_equal(weighted_matching(n, unit).total_weight, W(count))


def test_ties_extremes_and_ownership() raises:
    var e: List[E] = [
        E(0, 0, Int64.max),
        E(1, 0, 1),
        E(1, 0, 7),
        E(0, 1, 7),
        E(0, 2, 7),
        E(2, 3, 0),
    ]
    _check(4, e)
    var r = weighted_matching(4, e)
    var copy = r.copy()
    e.clear()
    r.mate[0] = -1
    assert_equal(copy.mate, [1, 0, -1, -1])
    assert_equal(copy.edge_ids, [2, 2, -1, -1])
    var tie = weighted_matching(3, [E(0, 2, 5), E(1, 2, 5)])
    assert_equal(tie.mate, [-1, 2, 1])
    _check(4, [E(0, 1, Int64.min), E(2, 3, Int64.min)])
    _check(4, [E(0, 1, Int64.max), E(3, 2, Int64.max)])
    _check(
        4, [E(0, 1, Int64.max), E(3, 2, Int64.min), E(0, 3, -2), E(1, 2, -2)]
    )


def test_limits() raises:
    for n in [Int.min, -1, 23, Int.max]:
        with assert_raises():
            _ = weighted_matching(n, [])
    for v in [Int.min, -1, 3, Int.max]:
        with assert_raises():
            _ = weighted_matching(3, [E(0, v, 1)], require_perfect=True)
        with assert_raises():
            _ = weighted_matching(3, [E(v, v, -1)])
    var path = List[E]()
    for u in range(21):
        path.append(E(u, u + 1, Int64.min))
    var m = weighted_matching(22, path, require_perfect=True)
    assert_true(m.feasible)
    assert_equal(m.total_weight, 11 * W(Int64.min))
    for u in range(22):
        assert_equal(m.mate[u], u ^ 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
