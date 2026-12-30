from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    BoundedEdge,
    min_cost_circulation,
    feasible_circulation,
)

comptime E = BoundedEdge
comptime Wide = SIMD[DType.int128, 1]


def _brute(
    e: List[E],
    costs: List[Int64],
    d: List[Int64],
    i: Int,
    mut balance: List[Int64],
) -> Int64:
    if i == len(e):
        return Int64(0) if balance == d else Int64.max
    ref a = e[i]
    var best = Int64.max
    for x in range(Int(a.lower), Int(a.upper) + 1):
        balance[a.source] -= Int64(x)
        balance[a.destination] += Int64(x)
        var tail = _brute(e, costs, d, i + 1, balance)
        balance[a.source] += Int64(x)
        balance[a.destination] -= Int64(x)
        if tail != Int64.max:
            best = min(best, tail + Int64(x) * costs[i])
    return best


def _check(e: List[E], costs: List[Int64], d: List[Int64]) raises:
    var n = len(d)
    var net = List[Int64](length=n, fill=0)
    var best = _brute(e, costs, d, 0, net)
    var answer = min_cost_circulation(n, e, costs, d)
    assert_equal(answer.feasible, best != Int64.max)
    if not answer.feasible:
        assert_equal(
            answer.violating_set, feasible_circulation(n, e, d).violating_set
        )
        assert_equal(len(answer.edge_flows), 0)
        assert_equal(len(answer.potentials), 0)
        return
    assert_equal(len(answer.violating_set), 0)
    assert_equal(len(answer.edge_flows), len(e))
    assert_equal(len(answer.potentials), n)
    var value = Int64(0)
    for i in range(len(e)):
        ref a = e[i]
        var f = answer.edge_flows[i]
        assert_true(a.lower <= f <= a.upper)
        value += f * costs[i]
        net[a.source] -= f
        net[a.destination] += f
        var reduced = (
            Wide(costs[i])
            + answer.potentials[a.source]
            - answer.potentials[a.destination]
        )
        if f < a.upper:
            assert_true(reduced >= 0)
        if f > a.lower:
            assert_true(reduced <= 0)
    assert_equal(net, d)
    assert_equal(value, best)
    assert_equal(answer.total_cost, best)


def test_all_ternary_costs_and_bounded_flows() raises:
    var e: List[E] = [
        E(0, 1, 0, 2),
        E(0, 1, 1, 2),
        E(1, 2, 0, 2),
        E(2, 0, 0, 1),
        E(1, 0, 0, 1),
    ]
    for code in range(243):
        var x = code
        var costs = List[Int64]()
        for _ in range(5):
            costs.append(Int64((x % 3) - 1))
            x //= 3
        for demand in range(-2, 4):
            _check(e, costs, [Int64(-demand), 0, Int64(demand)])
    _check([], [], [])
    _check([], [], [0, 1])
    _check([E(0, 0, 1, 5), E(0, 0, 0, 2)], [-7, 2], [0])


def test_random_disconnected_and_reverse_residuals() raises:
    var seed = UInt64(4401)
    for it in range(640):
        var n = 1 + it % 6
        var e = List[E]()
        var costs = List[Int64]()
        var d = List[Int64](length=n, fill=0)
        for _ in range(1 + it % 7):
            seed = seed * 6364136223846793005 + 1442695040888963407
            var u = Int(seed >> 32) % n
            var v = Int(seed >> 15) % n
            var low = Int64(seed % 2)
            var high = low + Int64((seed >> 13) % 3)
            e.append(E(u, v, low, high))
            costs.append(Int64((seed >> 9) % 33) - 16)
            var flow = high if seed % 3 == 0 else low
            d[u] -= flow
            d[v] += flow
        if it % 5 == 1:
            d[0] += 2
            d[n - 1] -= 2
        _check(e, costs, d)
    _check(
        [E(0, 1, 0, 3), E(0, 1, 0, 3), E(2, 3, 1, 3), E(3, 2, 0, 4)],
        [9, -1, 2, -6],
        [-3, 3, 0, 0],
    )


def test_extreme_exact_totals_and_narrowing() raises:
    var m = Int64.max
    var e = List[E]()
    var costs = List[Int64]()
    for i in range(8):
        e.append(E(0, 0, m, m))
        costs.append(m if i < 4 else -m)
    e.append(E(0, 0, 1, 1))
    costs.append(7)
    var p = min_cost_circulation(1, e, costs, [0])
    assert_equal(p.total_cost, 7)
    costs[8] = Int64.min
    assert_equal(min_cost_circulation(1, e, costs, [0]).total_cost, Int64.min)
    costs[8] = m
    assert_equal(min_cost_circulation(1, e, costs, [0]).total_cost, m)
    costs[0] = 0
    with assert_raises():
        _ = min_cost_circulation(1, e, costs, [0])
    assert_equal(p.edge_flows[0], m)
    with assert_raises():
        _ = min_cost_circulation(1, [E(0, 0, 2, 2)], [m], [0])
    with assert_raises():
        _ = min_cost_circulation(1, [E(0, 0, 0, 2)], [Int64.min], [0])
    var edges: List[E] = [E(0, 1, 0, 1), E(1, 2, 0, 1), E(2, 3, 0, 1)]
    var path = min_cost_circulation(
        4, edges, [Int64.min, Int64.min, -1], [0, 0, 0, 0]
    )
    assert_true(path.potentials[3] < Wide(Int64.min))
    var extreme = min_cost_circulation(
        2, [E(0, 1, 0, 1), E(0, 1, 0, 1)], [m, Int64.min], [-1, 1]
    )
    assert_equal(extreme.total_cost, Int64.min)
    assert_equal(extreme.edge_flows[1], 1)


def test_invalid_and_ownership() raises:
    with assert_raises():
        _ = min_cost_circulation(1, [], [1], [0])
    with assert_raises():
        _ = min_cost_circulation(1, [E(1, 0, 1, 2)], [-1], [0])
    with assert_raises():
        _ = min_cost_circulation(1, [E(0, 0, 2, 1)], [0], [0])
    with assert_raises():
        _ = min_cost_circulation(Int.max, [], [], [])
    var e: List[E] = [E(0, 1, 0, 3), E(1, 0, 0, 4)]
    var costs: List[Int64] = [3, -4]
    var plan = min_cost_circulation(2, e, costs, [0, 0])
    var copy = plan.copy()
    plan.edge_flows.clear()
    e.clear()
    costs.clear()
    assert_equal(copy.edge_flows[0], 3)
    assert_equal(copy.total_cost, -3)


def test_long_cycle_relaxation_in_both_edge_orders() raises:
    var n = 257
    var e = List[E]()
    var costs = List[Int64]()
    var d = List[Int64](length=n + 12, fill=0)
    for i in range(n):
        e.append(E(i, (i + 1) % n, 1, Int64(7 if i == 127 else 9)))
        costs.append(Int64(-257 if i == 1 else 1))
    for _ in range(2):
        var plan = min_cost_circulation(n + 12, e, costs, d)
        assert_equal(plan.total_cost, -7)
        for f in plan.edge_flows:
            assert_equal(f, 7)
        e.reverse()
        costs.reverse()


def _certify(e: List[E], costs: List[Int64], d: List[Int64]) raises -> Bool:
    # Feasibility plus the price inequalities prove optimality.
    var n = len(d)
    var plan = min_cost_circulation(n, e, costs, d)
    if not plan.feasible:
        assert_true(not feasible_circulation(n, e, d).feasible)
        return False
    var net = List[Wide](length=n, fill=0)
    var total = Wide(0)
    # The prices are distances from a free source, so one of them is zero
    # and every other one is attained by a residual arc.
    var tight = List[Bool](length=n, fill=False)
    for v in range(n):
        assert_true(plan.potentials[v] <= 0)
        tight[v] = plan.potentials[v] == 0
    for i in range(len(e)):
        ref a = e[i]
        var f = plan.edge_flows[i]
        assert_true(a.lower <= f <= a.upper)
        net[a.source] -= Wide(f)
        net[a.destination] += Wide(f)
        total += Wide(f) * Wide(costs[i])
        var reduced = (
            Wide(costs[i])
            + plan.potentials[a.source]
            - plan.potentials[a.destination]
        )
        if f < a.upper:
            assert_true(reduced >= 0)
            if reduced == 0:
                tight[a.destination] = True
        if f > a.lower:
            assert_true(reduced <= 0)
            if reduced == 0:
                tight[a.source] = True
    for v in range(n):
        assert_true(net[v] == Wide(d[v]))
        assert_true(tight[v])
    assert_true(total == Wide(plan.total_cost))
    return True


def test_large_capacities_against_price_certificates() raises:
    var seed = UInt64(7310)
    var solved = 0
    for trial in range(240):
        var n = 2 + trial % 27
        var shift = Int64([0, 4, 20, 40][trial % 4])
        var e = List[E]()
        var costs = List[Int64]()
        var d = List[Int64](length=n, fill=0)
        for i in range(n * (1 + trial % 5)):
            seed = seed * 6364136223846793005 + 1442695040888963407
            var word = Int(seed >> 33)
            var u = i % n
            var v = (word >> 4) % n
            if trial % 3 == 0:
                v = (u + 1 + word % 2) % n
            var low = Int64((word >> 9) % 3) << shift
            var high = low + (Int64((word >> 12) % 9) << shift)
            high += Int64(word % 2)
            e.append(E(u, v, low, high))
            costs.append(Int64((word >> 16) % 41) - 20)
            var f = high if word % 5 < 2 else low
            d[u] -= f
            d[v] += f
        if trial % 11 == 10:
            d[0] += Int64(1) << 50
            d[n - 1] -= Int64(1) << 50
        solved += Int(_certify(e, costs, d))
    assert_true(solved > 200)
    # One unit at a time could never finish these cycles.
    var ring = List[E]()
    var costs = List[Int64]()
    for v in range(50):
        ring.append(E(v, (v + 1) % 50, 0, (Int64(1) << 40) + Int64(v)))
        costs.append(Int64(1 if v else -60))
        ring.append(E((v + 1) % 50, v, 0, Int64(1) << Int64(v % 41)))
        costs.append(Int64(0 if v % 2 else 1))
    assert_true(_certify(ring, costs, List[Int64](length=50, fill=0)))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
