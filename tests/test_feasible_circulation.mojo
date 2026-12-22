from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import BoundedEdge, feasible_circulation

comptime E = BoundedEdge
comptime Wide = SIMD[DType.int128, 1]


def _brute(
    edges: List[E], d: List[Int64], i: Int, mut net: List[Int64]
) -> Bool:
    if i == len(edges):
        return net == d
    ref e = edges[i]
    for k in range(Int(e.lower), Int(e.upper) + 1):
        net[e.source] -= Int64(k)
        net[e.destination] += Int64(k)
        var ok = _brute(edges, d, i + 1, net)
        net[e.source] += Int64(k)
        net[e.destination] -= Int64(k)
        if ok:
            return True
    return False


def _check(e: List[E], d: List[Int64], want: Bool) raises:
    var n = len(d)
    var result = feasible_circulation(n, e, d)
    assert_equal(result.feasible, want)
    if want:
        assert_equal(len(result.edge_flows), len(e))
        assert_equal(len(result.violating_set), 0)
        var balances = List[Wide](length=n, fill=0)
        for i in range(len(e)):
            ref a = e[i]
            var f = result.edge_flows[i]
            assert_true(a.lower <= f <= a.upper)
            if a.source == a.destination:
                assert_equal(f, a.lower)
            balances[a.source] -= Wide(f)
            balances[a.destination] += Wide(f)
        for v in range(n):
            assert_true(balances[v] == Wide(d[v]))
    else:
        assert_equal(len(result.edge_flows), 0)
        ref set = result.violating_set
        assert_equal(len(set), n)
        var lower = Wide(0)
        var upper = Wide(0)
        var demand = Wide(0)
        for v in range(n):
            if set[v]:
                demand += Wide(d[v])
        for a in e:
            if set[a.source] and not set[a.destination]:
                lower -= Wide(a.upper)
                upper -= Wide(a.lower)
            elif not set[a.source] and set[a.destination]:
                lower += Wide(a.lower)
                upper += Wide(a.upper)
        assert_true(demand < lower or demand > upper)


def test_all_bounds_and_net_demands() raises:
    var pairs: List[Tuple[Int, Int]] = [(0, 1), (0, 1), (1, 2), (2, 0)]
    for code in range(256):
        var x = code
        var e = List[E]()
        for p in pairs:
            var a = Int64((x % 4) // 2)
            e.append(E(p[0], p[1], a, a + Int64(x % 2)))
            x //= 4
        for s in range(-3, 4):
            for t in range(-3, 4):
                var d: List[Int64] = [Int64(s), Int64(-s - t), Int64(t)]
                var net = List[Int64](length=3, fill=0)
                _check(e, d, _brute(e, d, 0, net))
    _check([], [], True)
    _check([], [0, 0, 0], True)
    _check([], [-1, 1, 0], False)
    _check([], [0, 0, 1], False)
    _check([], [0, 0, -1], False)


def test_seeded_loops_and_antiparallel_arcs() raises:
    var seed = UInt64(4201)
    for it in range(512):
        var n = 1 + it % 5
        var edges = List[E]()
        var d = List[Int64](length=n, fill=0)
        for _ in range(it % 8):
            seed = seed * 6364136223846793005 + 1442695040888963407
            var u = Int(seed >> 32) % n
            var v = Int(seed >> 15) % n
            var a = Int64(seed % 3)
            var b = a + Int64((seed >> 10) % 3)
            edges.append(E(u, v, a, b))
            var f = b if seed % 2 else a
            d[u] -= f
            d[v] += f
        if it % 3:
            d[0] += 2
            d[n - 1] -= 2
        var net = List[Int64](length=n, fill=0)
        _check(edges, d, _brute(edges, d, 0, net))


def test_split_super_edges_and_ownership() raises:
    var m = Int64.max
    _check(
        [E(0, 1, m, m), E(0, 1, m, m), E(1, 0, 0, m), E(1, 0, 0, m)],
        [0, 0],
        True,
    )
    _check([E(0, 1, m, m), E(0, 1, m, m), E(1, 0, 0, m)], [0, 0], False)
    _check([E(0, 1, 0, m), E(0, 2, 0, 1)], [Int64.min, m, 1], True)
    _check([E(0, 1, 0, m)], [Int64.min, m, 1], False)
    _check(
        [E(0, 0, m, m), E(1, 0, m, m), E(0, 1, 0, m), E(0, 1, 0, m)],
        [-m, m],
        True,
    )
    _check([], [m, m, 2], False)
    var edges: List[E] = [E(0, 1, 0, 8), E(1, 1, 2, 7)]
    var demands: List[Int64] = [-5, 5]
    var p = feasible_circulation(2, edges, demands)
    var q = p.copy()
    p.edge_flows.clear()
    edges.clear()
    demands.clear()
    assert_equal(q.edge_flows[0], 5)
    assert_equal(q.edge_flows[1], 2)


def test_validation_precedes_infeasibility() raises:
    for n in [Int.min, -1, Int.max]:
        with assert_raises():
            _ = feasible_circulation(n, [], [])
    with assert_raises():
        _ = feasible_circulation(1, [], [1, 2])
    for bad in [
        E(-1, 0, 0, 0),
        E(0, 2, 0, 0),
        E(1, 1, -1, 0),
        E(0, 1, 1, 0),
        E(Int.max, 0, 0, 1),
    ]:
        with assert_raises():
            _ = feasible_circulation(2, [E(0, 1, 1, 3), bad.copy()], [2, 1])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
