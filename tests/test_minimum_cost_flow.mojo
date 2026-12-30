"""Independent exhaustive feasible-flow oracle and residual certificates."""
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    CapacityEdge,
    CostEdge,
    MinCostFlowResult,
    edmonds_karp,
    min_cost_flow,
)


def check_certificate(
    n: Int,
    edges: List[CostEdge],
    source: Int,
    sink: Int,
    result: MinCostFlowResult,
) raises:
    var balances = List[Int64](length=n, fill=0)
    var cost = Int64(0)
    assert_equal(len(result.edge_flows), len(edges))
    assert_equal(len(result.residual_arcs), 2 * len(edges))
    for i in range(len(edges)):
        var flow = result.edge_flows[i]
        assert_true(flow >= 0 and flow <= edges[i].capacity)
        balances[edges[i].source] += flow
        balances[edges[i].destination] -= flow
        cost += flow * edges[i].cost
        var a = 2 * i
        assert_equal(result.residual_arcs[a].source, edges[i].source)
        assert_equal(result.residual_arcs[a].destination, edges[i].destination)
        assert_equal(result.residual_arcs[a + 1].source, edges[i].destination)
        assert_equal(result.residual_arcs[a + 1].destination, edges[i].source)
        assert_equal(
            result.residual_arcs[a].remaining, edges[i].capacity - flow
        )
        assert_equal(result.residual_arcs[a + 1].remaining, flow)
        if edges[i].source == edges[i].destination:
            assert_equal(flow, 0)
    for v in range(n):
        var expected = Int64(0)
        if v == source:
            expected = result.value
        elif v == sink:
            expected = -result.value
        assert_equal(balances[v], expected)
    assert_equal(cost, result.total_cost)
    # Bellman-Ford from an implicit super-source: no negative residual cycle
    # anywhere is an independent minimum-cost certificate for this flow value.
    var distance = List[Int64](length=n, fill=0)
    for iteration in range(n):
        var changed = False
        for a in range(len(result.residual_arcs)):
            if result.residual_arcs[a].remaining == 0:
                continue
            var u = result.residual_arcs[a].source
            var v = result.residual_arcs[a].destination
            var weight = edges[a // 2].cost
            if a % 2:
                weight = -weight
            if distance[v] > distance[u] + weight:
                distance[v] = distance[u] + weight
                changed = True
        if not changed:
            break
        assert_true(iteration < n - 1)


def exhaustive_optimum(
    n: Int, edges: List[CostEdge], source: Int, sink: Int, limit: Int64
) -> Tuple[Int64, Int64]:
    var combinations = 1
    for edge in edges:
        combinations *= Int(edge.capacity) + 1
    var best_value = Int64(0)
    var best_cost = Int64(0)
    for code in range(combinations):
        var remaining = code
        var balances = List[Int64](length=n, fill=0)
        var cost = Int64(0)
        for edge in edges:
            var flow = Int64(remaining % (Int(edge.capacity) + 1))
            remaining //= Int(edge.capacity) + 1
            balances[edge.source] += flow
            balances[edge.destination] -= flow
            cost += flow * edge.cost
        var value = balances[source]
        var feasible = (
            value >= 0 and value <= limit and balances[sink] == -value
        )
        for v in range(n):
            if v != source and v != sink and balances[v] != 0:
                feasible = False
        if feasible and (
            value > best_value or (value == best_value and cost < best_cost)
        ):
            best_value = value
            best_cost = cost
    return best_value, best_cost


def test_exhaustive_models() raises:
    var state = UInt64(20261004)
    for sample in range(240):
        var n = 2 + sample % 4
        var edges = List[CostEdge]()
        for _ in range(sample % 9):
            state = state * 6364136223846793005 + 1442695040888963407
            edges.append(
                CostEdge(
                    Int((state >> 32) % UInt64(n)),
                    Int((state >> 16) % UInt64(n)),
                    Int64(state % 3),
                    Int64((state >> 8) % 6),
                )
            )
        for source in range(n):
            var sink = (source + 1) % n
            for limit in range(4):
                var expected = exhaustive_optimum(
                    n, edges, source, sink, Int64(limit)
                )
                var result = min_cost_flow(
                    n, edges, source, sink, flow_limit=Int64(limit)
                )
                assert_equal(result.value, expected[0])
                assert_equal(result.total_cost, expected[1])
                check_certificate(n, edges, source, sink, result)
            var expected = exhaustive_optimum(n, edges, source, sink, Int64.max)
            var result = min_cost_flow(n, edges, source, sink)
            assert_equal(result.value, expected[0])
            assert_equal(result.total_cost, expected[1])
            check_certificate(n, edges, source, sink, result)


def test_reverse_rerouting_and_ownership() raises:
    var edges: List[CostEdge] = [
        CostEdge(0, 1, 1, 0),
        CostEdge(0, 2, 1, 0),
        CostEdge(1, 3, 1, 1),
        CostEdge(1, 4, 1, 2),
        CostEdge(2, 3, 1, 2),
        CostEdge(2, 4, 1, 100),
        CostEdge(3, 5, 1, 0),
        CostEdge(4, 5, 1, 0),
    ]
    var first = min_cost_flow(8, edges, 0, 5, flow_limit=Int64(1))
    assert_equal(first.total_cost, 1)
    assert_equal(first.edge_flows[2], 1)
    var result = min_cost_flow(8, edges, 0, 5)
    assert_equal(result.value, 2)
    assert_equal(result.total_cost, 4)
    assert_equal(result.edge_flows[2], 0)
    check_certificate(8, edges, 0, 5, result)
    var repeated = min_cost_flow(8, edges, 0, 5)
    for i in range(len(edges)):
        assert_equal(result.edge_flows[i], repeated.edge_flows[i])
    var copied = result.copy()
    result.edge_flows[0] = 0
    result.residual_arcs[0].remaining = 42
    edges[0].capacity = 42
    assert_equal(copied.edge_flows[0], 1)
    assert_equal(copied.residual_arcs[0].remaining, 0)


def test_invalid_and_empty_inputs() raises:
    var edges = List[CostEdge]()
    assert_equal(min_cost_flow(2, edges, 0, 1).value, 0)
    for n in [-1, 0, 1, Int.max]:
        with assert_raises():
            _ = min_cost_flow(n, edges, 0, 1)
    for source in [-1, 2]:
        with assert_raises():
            _ = min_cost_flow(2, edges, source, 1)
    for sink in [-1, 0, 2]:
        with assert_raises():
            _ = min_cost_flow(2, edges, 0, sink)
    with assert_raises():
        _ = min_cost_flow(2, edges, 0, 1, flow_limit=Int64(-1))
    var invalid: List[CostEdge] = [
        CostEdge(-1, 1, 0, 0),
        CostEdge(2, 1, 0, 0),
        CostEdge(0, -1, 0, 0),
        CostEdge(0, 2, 0, 0),
        CostEdge(1, 1, -1, 0),
        CostEdge(1, 1, 0, -1),
        CostEdge(1, 1, 0, Int64.min),
    ]
    for edge in invalid:
        var single: List[CostEdge] = [edge.copy()]
        with assert_raises():
            _ = min_cost_flow(2, single, 0, 1, flow_limit=Int64(0))


def test_numeric_boundaries() raises:
    var edges: List[CostEdge] = [CostEdge(0, 1, Int64.max, 0)]
    assert_equal(min_cost_flow(2, edges, 0, 1).value, Int64.max)
    edges.append(CostEdge(0, 1, 1, 0))
    with assert_raises():
        _ = min_cost_flow(2, edges, 0, 1)
    assert_equal(
        min_cost_flow(2, edges, 0, 1, flow_limit=Int64.max).value, Int64.max
    )
    edges = [CostEdge(0, 1, 1, Int64.max)]
    assert_equal(min_cost_flow(2, edges, 0, 1).total_cost, Int64.max)
    edges[0].capacity = 2
    with assert_raises():
        _ = min_cost_flow(2, edges, 0, 1)
    assert_equal(
        min_cost_flow(2, edges, 0, 1, flow_limit=Int64(1)).total_cost, Int64.max
    )
    edges = [CostEdge(0, 1, 1, Int64.max), CostEdge(1, 2, 1, Int64.max)]
    with assert_raises():
        _ = min_cost_flow(3, edges, 0, 2)
    # The unchecked path-cost/capacity product would even overflow Int128.
    var enormous = List[CostEdge]()
    for v in range(4):
        enormous.append(CostEdge(v, v + 1, Int64.max, Int64.max))
    with assert_raises():
        _ = min_cost_flow(5, enormous, 0, 4)
    # Overflowing paths in a side branch, and unused expensive alternatives,
    # must not reject a representable optimum. Unreachable costs are validated.
    edges.append(CostEdge(0, 3, 2, 1))
    edges.append(CostEdge(3, 0, 1, Int64.max))
    assert_equal(min_cost_flow(6, edges, 0, 3).total_cost, 2)
    edges.append(CostEdge(0, 2, 1, 0))
    assert_equal(
        min_cost_flow(6, edges, 0, 2, flow_limit=Int64(1)).total_cost, 0
    )
    # Overflow in the aggregate, not just a single product.
    edges = [CostEdge(0, 1, 1, Int64.max - 1), CostEdge(0, 1, 1, 2)]
    with assert_raises():
        _ = min_cost_flow(2, edges, 0, 1)
    edges[0].cost -= 1
    assert_equal(min_cost_flow(2, edges, 0, 1).total_cost, Int64.max)


def test_deep_path() raises:
    var edges = List[CostEdge]()
    for v in range(2048):
        edges.append(CostEdge(v, v + 1, 3, 2))
    var result = min_cost_flow(4096, edges, 0, 2048)
    assert_equal(result.value, 3)
    assert_equal(result.total_cost, 12288)
    for flow in result.edge_flows:
        assert_equal(flow, 3)


def test_capacity_scales_against_certificates() raises:
    # Residual cycles certify the cost, a separate solver the value.
    var state = UInt64(7309)
    for trial in range(180):
        var n = 4 + trial % 23
        var kind = trial % 6
        var shift = [0, 3, 12, 25, 40, 40][kind]
        var edges = List[CostEdge]()
        var plain = List[CapacityEdge]()
        for i in range(n * (2 + trial % 4)):
            state = state * 6364136223846793005 + 1442695040888963407
            var word = Int(state >> 33)
            var u = i % n
            var v = (word >> 5) % n
            if trial % 3 == 0:
                # Local arcs make long paths and long detours.
                v = min(n - 1, u + 1 + (word >> 5) % 3)
            var capacity = Int64((word >> 12) % 16) << Int64(shift)
            if kind == 5:
                # Every scale from one to 2^40 occurs.
                capacity = Int64(1) << Int64((word >> 12) % 41)
            capacity += Int64(word % 3)
            var cost = Int64((word >> 3) % (2 if trial % 5 == 0 else 60))
            edges.append(CostEdge(u, v, capacity, cost))
            plain.append(CapacityEdge(u, v, capacity))
        var most = edmonds_karp(n, plain, 0, n - 1).value
        for limit in [most // 3, max(Int64(0), most - 1), most, Int64.max]:
            var result = min_cost_flow(n, edges, 0, n - 1, flow_limit=limit)
            assert_equal(result.value, min(limit, most))
            check_certificate(n, edges, 0, n - 1, result)
        var full = min_cost_flow(n, edges, 0, n - 1)
        assert_equal(full.value, most)
        check_certificate(n, edges, 0, n - 1, full)


def test_scale_boundaries() raises:
    # Values around powers of two, split over edges of every binary size.
    for bits in [1, 2, 7, 31, 32, 61]:
        var top = Int64(1) << Int64(bits)
        for value in [top - 1, top, top + 1]:
            var edges = List[CostEdge]()
            for b in range(bits + 1):
                edges.append(CostEdge(0, 1, Int64(1) << Int64(b), Int64(b % 2)))
            edges.append(CostEdge(1, 2, value, 0))
            edges.append(CostEdge(2, 0, Int64.max, 0))
            var result = min_cost_flow(3, edges, 0, 2)
            assert_equal(result.value, value)
            check_certificate(3, edges, 0, 2, result)
    # A dead end that can absorb a large scale but passes nothing on.
    var trap: List[CostEdge] = [
        CostEdge(0, 1, 1 << 40, 0),
        CostEdge(1, 2, 1 << 40, 0),
        CostEdge(2, 1, 1 << 40, 0),
        CostEdge(2, 3, 1, 9),
        CostEdge(0, 3, 5, 50),
        CostEdge(1, 3, 1, 70),
    ]
    var result = min_cost_flow(4, trap, 0, 3)
    assert_equal(result.value, 7)
    assert_equal(result.total_cost, 9 + 70 + 250)
    check_certificate(4, trap, 0, 3, result)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
