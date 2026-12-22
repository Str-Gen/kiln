from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import CapacityEdge, max_flow, push_relabel_max_flow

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
        return
    var r = push_relabel_max_flow(n, edges, s, t)
    var ek = max_flow(n, edges, s, t)
    assert_equal(r.value, Int64(optimum))
    assert_equal(r.value, ek.value)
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
        for a in r.residual_arcs:
            if reached[a.source] and a.remaining:
                reached[a.destination] = True
    assert_equal(reached, r.source_side)
    for v in range(n):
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


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
