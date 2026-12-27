from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import WeightedEdge, minimum_mean_cycle, maximum_mean_cycle


def test_ties_and_range() raises:
    comptime E = WeightedEdge
    var edges: List[WeightedEdge] = [
        E(0, 1, Int64.max),
        E(1, 0, Int64.max),
        E(1, 1, Int64.max - 1),
    ]
    var hi = maximum_mean_cycle(2, edges)
    var lo = minimum_mean_cycle(2, edges)
    assert_true(Bool(hi) and Bool(lo))
    assert_true(hi.value().total_weight == 2 * Int128(Int64.max))
    assert_equal(lo.value().edge_indices, [2])
    assert_equal(hi.value().mean(), Float64(Int64.max))
    edges[0].weight = Int64.min
    edges[1].weight = Int64.min
    edges[2].weight = Int64.min + 1
    assert_true(
        minimum_mean_cycle(2, edges).value().total_weight
        == 2 * Int128(Int64.min)
    )
    assert_equal(maximum_mean_cycle(2, edges).value().edge_indices, [2])


def test_invalid_and_empty() raises:
    var edges = List[WeightedEdge]()
    assert_true(not minimum_mean_cycle(0, edges))
    with assert_raises():
        _ = minimum_mean_cycle(-1, edges)
    with assert_raises():
        _ = maximum_mean_cycle(1 << 31, edges)
    edges.append(WeightedEdge(0, 2, 1))
    assert_true(not maximum_mean_cycle(3, edges))
    with assert_raises():
        _ = maximum_mean_cycle(2, edges)
    edges[0].source = -1
    with assert_raises():
        _ = minimum_mean_cycle(3, edges)


def _enumerate(
    edges: List[WeightedEdge],
    start: Int,
    u: Int,
    seen: Int,
    total: Int128,
    length: Int,
    mut cycles: List[Tuple[Int128, Int]],
):
    for e in edges:
        if e.source != u:
            continue
        var v = e.destination
        var cost = total + Int128(e.weight)
        if v == start:
            cycles.append((cost, length + 1))
        elif v > start and not (seen & (1 << v)):
            _enumerate(
                edges, start, v, seen | (1 << v), cost, length + 1, cycles
            )


def _check(n: Int, edges: List[WeightedEdge]) raises:
    var cycles = List[Tuple[Int128, Int]]()
    for u in range(n):
        _enumerate(edges, u, u, 1 << u, 0, 0, cycles)
    comptime for maximum in [False, True]:
        var answer = maximum_mean_cycle(
            n, edges
        ) if maximum else minimum_mean_cycle(n, edges)
        assert_equal(Bool(answer), len(cycles) > 0)
        if answer:
            ref ids = answer.value().edge_indices
            assert_true(len(ids) > 0)
            var seen = 0
            var total = Int128(0)
            for i in range(len(ids)):
                assert_true(ids[i] >= 0 and ids[i] < len(edges))
                ref e = edges[ids[i]]
                assert_true(not (seen & (1 << e.source)))
                seen |= 1 << e.source
                assert_equal(
                    e.destination, edges[ids[(i + 1) % len(ids)]].source
                )
                total += Int128(e.weight)
            assert_true(total == answer.value().total_weight)
            for weight, length in cycles:
                var got = total * Int128(length)
                var other = weight * Int128(len(ids))
                assert_true(got >= other if maximum else got <= other)


def test_all_small_digraphs() raises:
    for n in range(1, 5):
        for bits in range(1 << (n * n if n < 4 else 12)):
            var edges = List[WeightedEdge]()
            var i = 0
            for u in range(n):
                for v in range(n):
                    if u == v and n == 4:
                        continue
                    if bits & (1 << i):
                        var cost = (i * 17 + bits) % 13 - 7
                        edges.append(WeightedEdge(u, v, Int64(cost)))
                    i += 1
            _check(n, edges)


def test_parallel_arcs_ties_and_disconnected_graphs() raises:
    comptime E = WeightedEdge
    _check(5, [E(2, 2, -1), E(1, 4, 0), E(4, 1, -2), E(1, 4, 0), E(0, 3, -50)])
    _check(
        7,
        [
            E(6, 5, Int64.min),
            E(5, 6, Int64.max),
            E(1, 6, Int64.min),
            E(2, 2, 0),
            E(2, 6, 0),
        ],
    )
    for seed in range(163):
        var edges = List[WeightedEdge]()
        for i in range(17):
            var u = (i * 29 + seed * 3) % 7
            var v = (i * i + seed * i + seed // 7) % 7
            var weight = Int64((seed * 19 + i * 53) % 73 - 41)
            edges.append(E(u, v, weight))
        _check(7, edges)
    var padded = [E(-1, 5, 0), E(0, 1, 1), E(1, 0, 4), E(1, 0, -1), E(0, 7, 9)]
    var core = ImmSpan(padded)[1:4]
    assert_equal(minimum_mean_cycle(2, core).value().mean(), Float64(0))
    assert_equal(maximum_mean_cycle(2, core).value().mean(), Float64(2.5))


def test_long_periodic_cycles_and_nonoptimal_first_choices() raises:
    # Both directions must select different parallel copies. The sums
    # are beyond Int64 and the first cost differences vanish in Float64.
    for n in [2, 17, 257]:
        var arcs = List[WeightedEdge]()
        var low = Int128(0)
        for u in range(n):
            var c = Int64.max - Int64(1 + u % 11)
            low += Int128(c)
            arcs.append(WeightedEdge(u, (u + 1) % n, c))
            arcs.append(WeightedEdge(u, (u + 1) % n, c + 1))
        var lo = minimum_mean_cycle(n, arcs)
        var hi = maximum_mean_cycle(n, arcs)
        assert_equal(len(lo.value().edge_indices), n)
        assert_equal(len(hi.value().edge_indices), n)
        assert_true(lo.value().total_weight == low)
        assert_true(hi.value().total_weight == low + Int128(n))
        # A separate loop rules out accepting a merely local optimum.
        arcs.append(WeightedEdge(n, n, -1))
        var result = minimum_mean_cycle(n + 1, arcs)
        assert_equal(result.value().edge_indices, [2 * n])
        arcs.clear()
        assert_true(result.value().total_weight == -1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
