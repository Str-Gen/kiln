from std.bit import count_trailing_zeros
from std.testing import (
    TestSuite,
    assert_true,
    assert_false,
    assert_equal,
    assert_raises,
)
from datastructures import (
    WeightedEdge,
    WeightedMatching,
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
    for n in [Int.min, -1, Int.max]:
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


def _choice(
    mask: Int,
    n: Int,
    ids: List[Int],
    adj: List[Int],
    edges: List[WeightedEdge],
    best: List[W],
    perfect: Bool,
) -> Tuple[W, Int]:
    # The least vertex can only pair with a larger vertex in this set.
    var u = Int(count_trailing_zeros(UInt64(mask)))
    var rest = mask & (mask - 1)
    var weight = W.min if perfect else best[rest]
    var partner = -1
    var available = rest & adj[u]
    while available:
        var v = Int(count_trailing_zeros(UInt64(available)))
        available &= available - 1
        var other = best[rest ^ (1 << v)]
        if other != W.min:
            var id = ids[u * n + v]
            var candidate = other + W(edges[id].weight)
            if candidate > weight:
                weight = candidate
                partner = v
    return weight, partner


def _subset_matching(n: Int, edges: List[E], perfect: Bool) -> WeightedMatching:
    # Exponential subset recurrence. It replays the documented tie rule:
    # least vertex first, exposure, then the smallest mate.
    var ids = List[Int](length=n * n, fill=-1)
    var adj = List[Int](length=n, fill=0)
    for i in range(len(edges)):
        ref e = edges[i]
        var u = min(e.source, e.destination)
        var v = max(e.source, e.destination)
        if u == v:
            continue
        var at = u * n + v
        if ids[at] < 0 or e.weight > edges[ids[at]].weight:
            ids[at] = i
            adj[u] |= 1 << v
    var mate = List[Int](length=n, fill=-1)
    var edge_ids = List[Int](length=n, fill=-1)
    if perfect and n % 2:
        return WeightedMatching(False, 0, mate^, edge_ids^)
    var limit = 1 << n
    var best = List[W](capacity=limit)
    best.append(0)
    for m in range(1, limit):
        var value, _ = _choice(m, n, ids, adj, edges, best, perfect)
        best.append(value)
    var mask = limit - 1
    var score = best[mask]
    if score == W.min:
        return WeightedMatching(False, 0, mate^, edge_ids^)
    # Replay only the chosen subproblems to avoid a decision table.
    while mask:
        var u = Int(count_trailing_zeros(UInt64(mask)))
        var _, v = _choice(mask, n, ids, adj, edges, best, perfect)
        mask &= mask - 1
        if v >= 0:
            mate[u] = v
            mate[v] = u
            edge_ids[u] = ids[u * n + v]
            edge_ids[v] = edge_ids[u]
            mask ^= 1 << v
    return WeightedMatching(True, score, mate^, edge_ids^)


def _random_edges(
    n: Int, count: Int, low: Int, span: Int, mut state: UInt64
) -> List[E]:
    var edges = List[E]()
    for _ in range(count):
        state = state * 6364136223846793005 + 1442695040888963407
        var word = Int(state >> 33)
        var weight = Int64(low + (word >> 20) % span)
        edges.append(E(word % n, (word >> 10) % n, weight))
    return edges^


def _same(n: Int, edges: List[E]) raises:
    for perfect in [False, True]:
        var expected = _subset_matching(n, edges, perfect)
        var result = weighted_matching(n, edges, require_perfect=perfect)
        assert_equal(result.feasible, expected.feasible)
        assert_equal(result.total_weight, expected.total_weight)
        assert_equal(result.mate, expected.mate)
        assert_equal(result.edge_ids, expected.edge_ids)


def test_ties_against_subset_recurrence() raises:
    var state = UInt64(7306)
    for trial in range(900):
        var n = 2 + trial % 12
        # Narrow ranges tie many optima, dense ones nest blossoms.
        var span = 1 + trial % 5
        var low = 1 if trial % 3 else -1
        var count = n * (1 + trial % (n + 1))
        _same(n, _random_edges(n, count, low, span, state))
    for trial in range(60):
        var n = 2 + trial % 11
        _same(n, _random_edges(n, 4 * n, 1, 1000, state))
        var extreme = List[E]()
        for e in _random_edges(n, 3 * n, 0, 4, state):
            var w = Int64.max - (e.weight // 2)
            if e.weight % 2:
                w = Int64.min + (e.weight // 2)
            extreme.append(E(e.source, e.destination, w))
        _same(n, extreme)
    for n in [17, 18]:
        _same(n, _random_edges(n, 6 * n, 1, 3, state))


def _check_union(
    n: Int, sizes: List[Int], low: Int, span: Int, mut state: UInt64
) raises:
    # Hide small independent components behind random labels. The optimum
    # is the sum of the components' optima from the subset recurrence.
    var names = List[Int]()
    for v in range(n):
        names.append(v)
    for v in range(n - 1, 0, -1):
        state = state * 6364136223846793005 + 1442695040888963407
        names.swap_elements(v, Int(state >> 33) % (v + 1))
    var edges = List[E]()
    var total = W(0)
    var best = W(0)
    var feasible = True
    var first = 0
    for size in sizes:
        var part = _random_edges(size, 3 * size, low, span, state)
        total += _subset_matching(size, part, False).total_weight
        var perfect = _subset_matching(size, part, True)
        feasible = feasible and perfect.feasible
        best += perfect.total_weight
        for e in part:
            edges.append(
                E(
                    names[first + e.source],
                    names[first + e.destination],
                    e.weight,
                )
            )
        first += size
    feasible = feasible and first == n
    for perfect in [False, True]:
        var result = weighted_matching(n, edges, require_perfect=perfect)
        assert_equal(result.feasible, feasible or not perfect)
        if not result.feasible:
            assert_equal(result.total_weight, W(0))
            continue
        assert_equal(result.total_weight, best if perfect else total)
        var sum = W(0)
        for u in range(n):
            var v = result.mate[u]
            if v < 0:
                assert_equal(result.edge_ids[u], -1)
                assert_false(perfect)
                continue
            assert_equal(result.mate[v], u)
            ref e = edges[result.edge_ids[u]]
            assert_true(
                (e.source == u and e.destination == v)
                or (e.source == v and e.destination == u)
            )
            if u < v:
                sum += W(e.weight)
        assert_equal(sum, result.total_weight)


def test_larger_unions_and_both_arithmetic_widths() raises:
    var state = UInt64(7307)
    for trial in range(120):
        # Sizes around 32 vertices cross the ordered-tie limit.
        var sizes = List[Int]()
        var n = 0
        var goal = [24, 31, 33, 60, 110][trial % 5]
        while n < goal:
            state = state * 6364136223846793005 + 1442695040888963407
            var size = 2 + 2 * (Int(state >> 33) % 5)
            if trial % 4 == 0:
                size += 1
            sizes.append(size)
            n += size
        _check_union(
            n, sizes, -3 if trial % 2 else 1, 4 + 40 * (trial % 3), state
        )
        if trial % 10 == 0:
            _check_union(n + 1, sizes, 1, 9, state)
    for n in [31, 32, 33, 34]:
        # Any perfect matching of a complete graph with equal weights.
        var edges = List[E]()
        for u in range(n):
            for v in range(u):
                edges.append(E(u, v, Int64.max))
        var result = weighted_matching(n, edges)
        assert_equal(result.total_weight, W(n // 2) * W(Int64.max))
        if n <= 32:
            # Early exposure costs weight, so pair consecutive vertices.
            for v in range(n - n % 2):
                assert_equal(result.mate[v + n % 2], (v ^ 1) + n % 2)


def test_cardinality_on_larger_graphs() raises:
    var state = UInt64(7308)
    for trial in range(40):
        var n = 30 + 2 * trial
        var edges = List[E]()
        var plain = List[UndirectedEdge]()
        for e in _random_edges(n, n + n // 3, 1, 1, state):
            edges.append(e.copy())
            plain.append(UndirectedEdge(e.source, e.destination))
            # Chords of length two build long nested blossoms.
            if trial % 2 and e.source + 2 < n:
                edges.append(E(e.source, e.source + 2, 1))
                plain.append(UndirectedEdge(e.source, e.source + 2))
        var count = 0
        var mate = general_matching(n, plain)
        for u in range(n):
            count += Int(mate[u] > u)
        assert_equal(weighted_matching(n, edges).total_weight, W(count))
        assert_equal(
            weighted_matching(n, edges, require_perfect=True).feasible,
            2 * count == n,
        )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
