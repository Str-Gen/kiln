from std.testing import (
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
    TestSuite,
)
from datastructures import (
    CapacityEdge,
    MaxFlowResult,
    edmonds_karp,
    max_flow,
)


def check_certificate(
    n: Int, edges: List[CapacityEdge], source: Int, sink: Int
) raises:
    # Independent oracle: enumerate every s-t partition, no residual algorithm.
    var optimum = Int64.max
    for mask in range(1 << n):
        if not (mask & (1 << source)) or mask & (1 << sink):
            continue
        var capacity = Int64(0)
        for edge in edges:
            if mask & (1 << edge.source) and not (
                mask & (1 << edge.destination)
            ):
                capacity += edge.capacity
        optimum = min(optimum, capacity)
    _audit(n, edges, source, sink, max_flow(n, edges, source, sink), optimum)
    _audit(
        n, edges, source, sink, edmonds_karp(n, edges, source, sink), optimum
    )


def _audit(
    n: Int,
    edges: List[CapacityEdge],
    source: Int,
    sink: Int,
    result: MaxFlowResult,
    optimum: Int64,
) raises:
    assert_equal(result.value, optimum)
    assert_equal(len(result.edge_flows), len(edges))
    assert_equal(len(result.residual_arcs), 2 * len(edges))
    assert_equal(len(result.source_side), n)
    assert_true(result.source_side[source])
    assert_false(result.source_side[sink])
    var balance = List[Int64](length=n, fill=0)
    var cut_position = 0
    var cut_capacity = Int64(0)
    for i in range(len(edges)):
        var edge = edges[i].copy()
        var flow = result.edge_flows[i]
        assert_true(flow >= 0 and flow <= edge.capacity)
        if edge.source == edge.destination:
            assert_equal(flow, 0)
        balance[edge.source] += flow
        balance[edge.destination] -= flow
        var forward = result.residual_arcs[2 * i].copy()
        var reverse = result.residual_arcs[2 * i + 1].copy()
        assert_equal(forward.source, edge.source)
        assert_equal(forward.destination, edge.destination)
        assert_equal(reverse.source, edge.destination)
        assert_equal(reverse.destination, edge.source)
        assert_equal(forward.remaining, edge.capacity - flow)
        assert_equal(reverse.remaining, flow)
        if (
            result.source_side[edge.source]
            and not result.source_side[edge.destination]
        ):
            assert_true(cut_position < len(result.cut_edge_indices))
            assert_equal(result.cut_edge_indices[cut_position], i)
            cut_position += 1
            cut_capacity += edge.capacity
    assert_equal(cut_position, len(result.cut_edge_indices))
    assert_equal(cut_capacity, result.value)
    for v in range(n):
        var expected = Int64(0)
        if v == source:
            expected = result.value
        elif v == sink:
            expected = -result.value
        assert_equal(balance[v], expected)
    # Independent repeated edge scans audit the exact residual reachable set.
    var reachable = List[Bool](length=n, fill=False)
    reachable[source] = True
    for _ in range(n):
        for arc in result.residual_arcs:
            if reachable[arc.source] and arc.remaining > 0:
                reachable[arc.destination] = True
    for v in range(n):
        assert_equal(result.source_side[v], reachable[v])


def test_exhaustive_small_networks() raises:
    for code in range(729):
        var state = code
        var edges = List[CapacityEdge]()
        for u in range(3):
            for v in range(3):
                if u == v:
                    continue
                var digit = state % 3
                state //= 3
                if digit:
                    edges.append(CapacityEdge(u, v, Int64(digit - 1)))
        for source in range(3):
            for sink in range(3):
                if source != sink:
                    check_certificate(3, edges, source, sink)


def test_seeded_multigraphs() raises:
    var state = UInt64(20261004)
    for sample in range(200):
        var n = 2 + sample % 7
        var edges = List[CapacityEdge]()
        for _ in range(sample % 41):
            state = state * 6364136223846793005 + 1442695040888963407
            edges.append(
                CapacityEdge(
                    Int((state >> 32) % UInt64(n)),
                    Int((state >> 16) % UInt64(n)),
                    Int64(state % 17),
                )
            )
        for source in range(n):
            check_certificate(n, edges, source, (source + 1) % n)


def test_reverse_cancellation_and_ownership() raises:
    var edges: List[CapacityEdge] = [
        CapacityEdge(0, 1, 1),
        CapacityEdge(0, 2, 1),
        CapacityEdge(1, 3, 1),
        CapacityEdge(1, 4, 1),
        CapacityEdge(2, 3, 1),
        CapacityEdge(3, 5, 1),
        CapacityEdge(4, 5, 1),
    ]
    check_certificate(6, edges, 0, 5)
    var result = max_flow(6, edges, 0, 5)
    assert_equal(result.value, 2)
    # First BFS uses 1->3. Second must cancel it using the reverse arc.
    assert_equal(result.edge_flows[2], 0)
    assert_equal(result.edge_flows[3], 1)
    assert_equal(result.edge_flows[4], 1)
    var again = max_flow(6, edges, 0, 5)
    for i in range(len(edges)):
        assert_equal(result.edge_flows[i], again.edge_flows[i])
        assert_equal(edges[i].capacity, 1)
    var copied = result.copy()
    result.edge_flows[0] = 99
    result.residual_arcs[0].remaining = 99
    result.source_side[0] = False
    result.cut_edge_indices[0] = 99
    edges.clear()
    var moved = copied^
    assert_equal(moved.edge_flows[0], 1)
    assert_equal(moved.residual_arcs[0].remaining, 0)
    assert_true(moved.source_side[0])
    assert_equal(moved.cut_edge_indices[0], 0)


def test_parallel_antiparallel_loops_and_disconnected() raises:
    var edges: List[CapacityEdge] = [
        CapacityEdge(0, 1, 2),
        CapacityEdge(0, 1, 3),
        CapacityEdge(1, 0, 7),
        CapacityEdge(1, 2, 4),
        CapacityEdge(0, 0, 8),
        CapacityEdge(2, 2, 9),
        CapacityEdge(2, 0, 6),
        CapacityEdge(0, 2, 0),
        CapacityEdge(3, 4, 10),
    ]
    for source in range(5):
        for sink in range(5):
            if source != sink:
                check_certificate(5, edges, source, sink)
    assert_equal(max_flow(5, edges, 0, 2).value, 4)
    var empty = List[CapacityEdge]()
    check_certificate(5, empty, 4, 0)


def test_invalid_inputs() raises:
    var empty = List[CapacityEdge]()
    for n in [-1, 0, 1, Int.max]:
        with assert_raises():
            _ = max_flow(n, empty, 0, 1)
    for terminal in [-1, 2]:
        with assert_raises():
            _ = max_flow(2, empty, terminal, 1)
        with assert_raises():
            _ = max_flow(2, empty, 0, terminal)
    with assert_raises():
        _ = max_flow(2, empty, 0, 0)
    for endpoint in [-1, 2]:
        var bad: List[CapacityEdge] = [CapacityEdge(endpoint, 1, 1)]
        with assert_raises():
            _ = max_flow(2, bad, 0, 1)
        bad[0] = CapacityEdge(0, endpoint, 1)
        with assert_raises():
            _ = max_flow(2, bad, 0, 1)
    # Validate unreachable loops as well as edges on augmenting paths.
    var negative: List[CapacityEdge] = [CapacityEdge(2, 2, -1)]
    with assert_raises():
        _ = max_flow(3, negative, 0, 1)
    assert_equal(negative[0].capacity, -1)


def test_numeric_limits() raises:
    var edges: List[CapacityEdge] = [
        CapacityEdge(0, 1, Int64.max),
        CapacityEdge(0, 1, Int64.max),
        CapacityEdge(1, 2, Int64.max),
        CapacityEdge(2, 0, Int64.max),
        CapacityEdge(0, 0, Int64.max),
    ]
    # Large aggregate input capacity is legal if the optimum is representable.
    var result = max_flow(3, edges, 0, 2)
    assert_equal(result.value, Int64.max)
    assert_equal(result.edge_flows[0], Int64.max)
    assert_equal(result.edge_flows[1], 0)
    assert_equal(result.edge_flows[3], 0)
    assert_equal(result.edge_flows[4], 0)
    edges.append(CapacityEdge(0, 2, 1))
    with assert_raises():
        _ = max_flow(3, edges, 0, 2)
    assert_equal(edges[0].capacity, Int64.max)
    edges[2].capacity = 0
    assert_equal(max_flow(3, edges, 0, 2).value, 1)
    edges[2].capacity = Int64.max - 1
    assert_equal(max_flow(3, edges, 0, 2).value, Int64.max)


def test_deep_path_and_isolated_vertices() raises:
    var edges = List[CapacityEdge]()
    for v in range(4095):
        edges.append(CapacityEdge(v, v + 1, 3))
    var result = max_flow(8192, edges, 0, 4095)
    assert_equal(result.value, 3)
    assert_equal(len(result.cut_edge_indices), 1)
    assert_equal(result.cut_edge_indices[0], 0)
    for flow in result.edge_flows:
        assert_equal(flow, 3)
    for v in range(1, 8192):
        assert_false(result.source_side[v])


def test_edmonds_karp_contract() raises:
    var m = Int64.max
    var edges: List[CapacityEdge] = [
        CapacityEdge(0, 1, m),
        CapacityEdge(1, 2, m),
        CapacityEdge(0, 2, 1),
    ]
    with assert_raises():
        _ = edmonds_karp(3, edges, 0, 2)
    edges[2].capacity = 0
    assert_equal(edmonds_karp(3, edges, 0, 2).value, m)
    assert_equal(edmonds_karp(3, edges[1:3], 0, 2).value, 0)
    with assert_raises():
        _ = edmonds_karp(3, edges, 1, 1)
    with assert_raises():
        _ = edmonds_karp(2, edges, 0, 1)
    with assert_raises():
        _ = edmonds_karp(0, [], 0, 1)


def test_solvers_agree_on_larger_networks() raises:
    var state = UInt64(7304)
    for sample in range(60):
        var n = 20 + 3 * sample
        var edges = List[CapacityEdge]()
        for i in range(n * (2 + sample % 5)):
            state = state * 6364136223846793005 + 1442695040888963407
            var word = Int(state >> 33)
            var u = i % n
            var v = word % n
            if sample % 2:
                # Mostly local arcs give long augmenting paths.
                v = min(n - 1, u + 1 + word % 4)
            edges.append(CapacityEdge(u, v, Int64((word >> 12) % 50)))
        var first = max_flow(n, edges, 0, n - 1)
        var second = edmonds_karp(n, edges, 0, n - 1)
        _audit(n, edges, 0, n - 1, first, second.value)
        # Both report the smallest source side of a minimum cut.
        assert_equal(first.source_side, second.source_side)
        assert_equal(first.cut_edge_indices, second.cut_edge_indices)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
