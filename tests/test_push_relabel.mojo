from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    CapacityEdge,
    MaxFlowResult,
    edmonds_karp,
    push_relabel_max_flow,
)

comptime E = CapacityEdge
comptime Wide = SIMD[DType.int128, 1]


def _check(n: Int, edges: List[E], s: Int, t: Int) raises:
    var optimum = Wide.max
    var common = (1 << n) - 1
    for mask in range(1 << n):
        if not (mask & (1 << s)) or mask & (1 << t):
            continue
        var total = Wide(0)
        for e in edges:
            if mask & (1 << e.source) and not (mask & (1 << e.destination)):
                total += Wide(e.capacity)
        if total < optimum:
            common = mask
            optimum = total
        elif total == optimum:
            common &= mask
    if optimum > Wide(Int64.max):
        with assert_raises():
            _ = push_relabel_max_flow(n, edges, s, t)
        with assert_raises():
            _ = push_relabel_max_flow[use_gap=False](n, edges, s, t)
        return
    var ek = edmonds_karp(n, edges, s, t)
    assert_equal(ek.value, Int64(optimum))
    _certificate(
        n, edges, s, t, push_relabel_max_flow(n, edges, s, t), optimum, common
    )
    _certificate(
        n,
        edges,
        s,
        t,
        push_relabel_max_flow[use_gap=False](n, edges, s, t),
        optimum,
        common,
    )


def _certificate(
    n: Int,
    edges: List[E],
    s: Int,
    t: Int,
    r: MaxFlowResult,
    optimum: Wide,
    common: Int = -1,
) raises:
    assert_equal(r.value, Int64(optimum))
    assert_equal(len(r.edge_flows), len(edges))
    assert_equal(len(r.source_side), n)
    assert_equal(len(r.residual_arcs), 2 * len(edges))
    var net = List[Wide](length=n, fill=0)
    var cut = List[Int]()
    var cap = Wide(0)
    for i in range(len(edges)):
        ref e = edges[i]
        var f = r.edge_flows[i]
        assert_true(0 <= f <= e.capacity)
        if e.source == e.destination:
            assert_equal(f, 0)
        net[e.source] -= Wide(f)
        net[e.destination] += Wide(f)
        for j in range(2):
            ref a = r.residual_arcs[2 * i + j]
            assert_equal(a.source, e.source if j == 0 else e.destination)
            assert_equal(a.destination, e.destination if j == 0 else e.source)
            assert_equal(a.remaining, e.capacity - f if j == 0 else f)
        if r.source_side[e.source] and not r.source_side[e.destination]:
            cut.append(i)
            cap += Wide(e.capacity)
    assert_true(cap == optimum)
    assert_equal(cut, r.cut_edge_indices)
    var reached = List[Bool](length=n, fill=False)
    reached[s] = True
    for _ in range(n):
        var changed = False
        for a in r.residual_arcs:
            if reached[a.source] and a.remaining and not reached[a.destination]:
                reached[a.destination] = True
                changed = True
        if not changed:
            break
    assert_true(reached[s] and not reached[t])
    assert_equal(reached, r.source_side)
    for v in range(n):
        if common >= 0:
            assert_equal(reached[v], (common & (1 << v)) != 0)
        assert_true(
            net[v] == (-optimum if v == s else (optimum if v == t else Wide(0)))
        )


def test_all_small_cuts() raises:
    for code in range(729):
        var x = code
        var edges = List[E]()
        for u in range(3):
            for v in range(3):
                if u != v:
                    edges.append(E(u, v, Int64(x % 3)))
                    x //= 3
        for s in range(3):
            for t in range(3):
                if s != t:
                    _check(3, edges, s, t)
    for mask in range(4096):
        var edges = List[E]()
        var bit = 0
        for u in range(4):
            for v in range(4):
                if u != v:
                    if mask & (1 << bit):
                        edges.append(E(u, v, 1))
                    bit += 1
        _check(4, edges, 0, 3)


def test_parallel_arcs_dead_ends_and_loops() raises:
    var seed = UInt64(4101)
    for code in range(320):
        var n = 2 + code % 7
        var edges = List[E]()
        for i in range(code % 43):
            seed = seed * 6364136223846793005 + 1442695040888963407
            var u = Int(seed >> 32) % n
            var v = Int(seed >> 16) % n
            edges.append(E(u, v, Int64(seed % 21)))
            if i % 7 == 0:
                edges.append(E(u, v, 5))
                edges.append(E(v, u, 3))
        _check(n, edges, 0, n - 1)
        edges.reverse()
        _check(n, edges, n - 1, 0)
    _check(2, [], 1, 0)


def test_wide_preflows_and_snapshot() raises:
    var m = Int64.max
    _check(
        3, [E(0, 1, m), E(0, 1, m), E(1, 0, m), E(1, 1, m), E(1, 2, m)], 0, 2
    )
    _check(
        4, [E(0, 1, m), E(0, 2, m), E(1, 2, m), E(1, 3, 3), E(2, 3, 2)], 0, 3
    )
    _check(4, [E(0, 1, m), E(0, 2, m), E(1, 3, m), E(2, 3, m)], 0, 3)
    _check(2, [E(0, 1, m), E(0, 1, 1)], 0, 1)
    _check(
        4, [E(0, 1, m), E(0, 2, m), E(1, 2, m), E(2, 1, m), E(3, 0, m)], 0, 3
    )
    var edges: List[E] = [
        E(-1, 5, -1),
        E(0, 1, 8),
        E(1, 2, 5),
        E(0, 2, 0),
        E(1, 3, 1),
    ]
    var snapshot = push_relabel_max_flow(3, edges[1:4], 0, 2)
    edges.clear()
    var copy = snapshot.copy()
    snapshot.edge_flows.clear()
    assert_equal(copy.value, 5)
    assert_equal(copy.cut_edge_indices, [1, 2])
    assert_equal(copy.edge_flows[0], 5)


def test_invalid_and_long_paths() raises:
    for n in [Int.min, -1, 0, 1, Int.max]:
        with assert_raises():
            _ = push_relabel_max_flow(n, [], 0, 1)
    for bad in [Int.min, -1, 2, Int.max]:
        with assert_raises():
            _ = push_relabel_max_flow(2, [], bad, 1)
        with assert_raises():
            _ = push_relabel_max_flow(2, [], 0, bad)
        with assert_raises():
            _ = push_relabel_max_flow(2, [E(0, 1, 5), E(0, bad, 0)], 0, 1)
    with assert_raises():
        _ = push_relabel_max_flow(2, [], 0, 0)
    with assert_raises():
        _ = push_relabel_max_flow(3, [E(2, 2, -1)], 0, 1)
    var edges = List[E]()
    for u in range(32768):
        edges.append(E(u, u + 1, 7))
        edges.append(E(u, u, 1))
    var r = push_relabel_max_flow(65537, edges, 0, 32768)
    assert_equal(r.value, 7)
    for i in range(32768):
        assert_equal(r.edge_flows[2 * i], 7)
        assert_equal(r.edge_flows[2 * i + 1], 0)
    var back = push_relabel_max_flow(65537, edges, 0, 65536)
    assert_equal(back.value, 0)
    assert_true(back.source_side[32768])


def test_gap_relabeling_bottlenecks_and_dead_regions() raises:
    # A thin exit after many active vertices and a collision-rich graph
    # whose residual source side may include almost every vertex.
    var seed = UInt64(4101)
    for n in [2, 16, 129, 513]:
        for mode in range(3):
            for _ in range(11):
                var edges = List[E]()
                for i in range(n):
                    seed = seed * 6364136223846793005 + 1442695040888963407
                    if i == 0:
                        continue
                    var x = Int(seed >> 32)
                    if mode == 0:
                        edges.append(E(0, i, Int64(x % 21)))
                        edges.append(E(0, i, 5))
                        if i < n - 1:
                            edges.append(E(i, n - 1, Int64((x >> 8) % 14)))
                    elif mode == 1:
                        edges.append(
                            E(
                                i - 1,
                                i,
                                Int64(1 if i == n - 1 else 32 + (x % 11)),
                            )
                        )
                        edges.append(E(i, i - 1, Int64(x % 7)))
                    else:
                        edges.append(E(i - 1, i, Int64(1 + x % 9)))
                        for j in range(3):
                            var v = (x >> (6 * j)) % n
                            if v != i - 1:
                                edges.append(
                                    E(i - 1, v, Int64((x >> (4 * j)) % 31))
                                )
                var ek = edmonds_karp(n, edges, 0, n - 1)
                var gap = push_relabel_max_flow[use_gap=True](
                    n, Span(edges), 0, n - 1
                )
                _certificate(n, edges, 0, n - 1, gap, Wide(ek.value))
                assert_equal(gap.source_side, ek.source_side)
                assert_equal(gap.cut_edge_indices, ek.cut_edge_indices)
                var plain = push_relabel_max_flow[use_gap=False](
                    n, Span(edges), 0, n - 1
                )
                _certificate(n, edges, 0, n - 1, plain, Wide(ek.value))
                assert_equal(plain.source_side, ek.source_side)

    var many = List[E]()
    for v in range(1, 1024):
        many.append(E(0, v, 7))
        many.append(E(v, 1024, 5))
    many.append(E(1024, 1025, 1))
    var result = push_relabel_max_flow[use_gap=True](1026, many, 0, 1025)
    _certificate(1026, many, 0, 1025, result, Wide(1))
    assert_equal(result.cut_edge_indices, [len(many) - 1])


def _compare(n: Int, edges: List[E], s: Int, t: Int) raises:
    var ek = edmonds_karp(n, edges, s, t)
    var gap = push_relabel_max_flow(n, edges, s, t)
    var plain = push_relabel_max_flow[use_gap=False](n, edges, s, t)
    _certificate(n, edges, s, t, gap, Wide(ek.value))
    _certificate(n, edges, s, t, plain, Wide(ek.value))
    assert_equal(gap.source_side, ek.source_side)
    assert_equal(plain.source_side, ek.source_side)
    assert_equal(
        gap.edge_flows, push_relabel_max_flow(n, edges, s, t).edge_flows
    )


def test_layers_grids_and_returned_excess() raises:
    # These need many relabels, gaps at several heights and repeated exact
    # labeling, and send most of the first preflow back to the source.
    var seed = UInt64(7303)
    for trial in range(36):
        var kind = trial % 3
        var width = 2 + trial % 11
        var depth = 3 + trial // 3
        var n = width * depth + 2
        var edges = List[E]()
        for v in range(width):
            edges.append(E(n - 2, v, 1000))
            edges.append(E(width * (depth - 1) + v, n - 1, Int64(1 + v % 3)))
        for d in range(depth):
            for v in range(width):
                var u = d * width + v
                for j in range(3):
                    seed = seed * 6364136223846793005 + 1442695040888963407
                    var word = Int(seed >> 33)
                    var capacity = Int64(word % 40)
                    var to: Int
                    if kind == 0:
                        # Forward layers with a few arcs that skip back.
                        to = ((d + 1) % depth) * width + (word >> 8) % width
                    elif kind == 1:
                        # A grid with capacities in both directions.
                        to = u + 1 if j == 0 else u + width
                        if j == 2:
                            to = u - 1
                        if to < 0 or to >= n - 2:
                            continue
                    else:
                        # Narrow middle layers cut off later regions.
                        to = u + width
                        if to >= n - 2:
                            continue
                        if d == depth // 2:
                            capacity = 1
                    edges.append(E(u, to, capacity))
        _compare(n, edges, n - 2, n - 1)
        _compare(n, edges, 0, n - 1)
    # Successively worse detours below a long chain.
    for n in [3, 4, 5, 40, 300]:
        var edges = List[E]()
        for v in range(n - 1):
            edges.append(E(v, v + 1, Int64(n - v)))
            edges.append(E(0, v + 1, 2))
            edges.append(E(v + 1, 0, 1))
            if v + 2 < n:
                edges.append(E(v, v + 2, 1))
                edges.append(E(v + 2, v, 3))
        _compare(n, edges, 0, n - 1)
        _compare(n, edges, n - 1, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
