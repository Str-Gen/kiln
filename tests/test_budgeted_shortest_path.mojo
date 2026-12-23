from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    WeightedEdge,
    MultiSourceDijkstra,
    budgeted_shortest_path,
)

comptime E = WeightedEdge


def _check(
    n: Int, edges: List[E], usage: List[Int], s: Int, t: Int, b: Int
) raises:
    # Construct every feasible resource state, without dominance pruning.
    var expanded = List[E]()
    for i in range(len(edges)):
        ref e = edges[i]
        for k in range(b - usage[i] + 1):
            expanded.append(
                E(
                    e.source + n * k,
                    e.destination + n * (k + usage[i]),
                    e.weight,
                )
            )
    var work = MultiSourceDijkstra(n * (b + 1), expanded)
    work.search([s])
    var want = Int64(-1)
    var units = 0
    for k in range(b + 1):
        var value = work.result().distances[t + n * k]
        if value >= 0 and (want < 0 or value < want):
            want = value
            units = k
    var path = budgeted_shortest_path(n, edges, usage, s, t, b)
    assert_equal(path.reachable, want >= 0)
    assert_equal(path.cost, max(want, Int64(0)))
    assert_equal(path.used, units)
    assert_true(1 <= path.settled_labels <= n * (b + 1))
    assert_true(1 <= path.peak_pending <= len(expanded) + 1)
    if not path.reachable:
        assert_equal(len(path.edge_indices), 0)
        return
    var seen = List[Bool](length=n, fill=False)
    seen[s] = True
    var at = s
    var cost = Int64(0)
    var spent = 0
    for id in path.edge_indices:
        assert_true(0 <= id < len(edges))
        assert_equal(edges[id].source, at)
        cost += edges[id].weight
        spent += usage[id]
        at = edges[id].destination
        assert_true(not seen[at])
        seen[at] = True
    assert_equal(at, t)
    assert_equal(cost, want)
    assert_equal(spent, units)


def test_expanded_graphs() raises:
    var seed = UInt64(3801)
    for it in range(144):
        var n = 1 + it % 8
        var edges = List[E]()
        var usage = List[Int]()
        for _ in range((5 * it) % 33):
            seed = seed * 6364136223846793005 + 1442695040888963407
            var u = Int(seed >> 32) % n
            var v = Int(seed >> 20) % n
            edges.append(E(u, v, Int64(seed % 9)))
            usage.append(Int(seed >> 8) % 5)
        for k in range(7):
            for s in range(n):
                _check(n, edges, usage, s, (s + 1 + it // 8) % n, k)


def test_tradeoffs_ties_and_dominance() raises:
    var edges: List[E] = [
        E(0, 1, 0),
        E(0, 1, 2),
        E(0, 1, 2),
        E(1, 3, 1),
        E(0, 2, 2),
        E(2, 3, 1),
        E(1, 1, 0),
        E(1, 0, 0),
    ]
    var use: List[Int] = [6, 2, 1, 3, 2, 1, 0, 0]
    for budget in range(13):
        for t in range(4):
            _check(4, edges, use, 0, t, budget)
    var p = budgeted_shortest_path(4, edges, use, 0, 3, 4)
    assert_equal(p.edge_indices, [4, 5])
    var rows = List[E]()
    var costs = List[Int]()
    for i in range(256):
        rows.append(E(0, 1, Int64(i)))
        costs.append(255 - i)
    rows.append(E(1, 2, 300))
    costs.append(156)
    var frontier = budgeted_shortest_path(3, rows, costs, 0, 2, 256)
    assert_equal(frontier.cost, 455)
    assert_equal(frontier.used, 256)
    assert_equal(frontier.edge_indices, [155, 256])
    assert_equal(frontier.settled_labels, 258)
    for i in range(256):
        costs[i] = i
    var dominated = budgeted_shortest_path(3, rows, costs, 0, 2, 256)
    assert_equal(dominated.settled_labels, 3)
    assert_equal(dominated.edge_indices, [0, 256])
    rows.clear()
    costs.clear()
    assert_equal(frontier.edge_indices, [155, 256])


def test_extreme_costs_and_budgets() raises:
    var m = Int64.max
    var e: List[E] = [E(0, 1, m), E(1, 2, 1), E(1, 3, 0), E(3, 2, 0)]
    var res: List[Int] = [Int.max, 1, 0, 0]
    var p = budgeted_shortest_path(4, e, res, 0, 2, Int.max)
    assert_equal(p.cost, m)
    assert_equal(p.used, Int.max)
    assert_equal(p.edge_indices, [0, 2, 3])
    res[1] = 0
    assert_equal(budgeted_shortest_path(4, e, res, 0, 2, Int.max).cost, m)
    res[2] = 1
    with assert_raises():
        _ = budgeted_shortest_path(4, e, res, 0, 2, Int.max)
    assert_true(
        not budgeted_shortest_path(4, e, res, 0, 2, Int.max - 1).reachable
    )
    res[1] = 1
    assert_true(not budgeted_shortest_path(4, e, res, 0, 2, Int.max).reachable)
    var chain = List[E]()
    for i in range(30000):
        chain.append(E(i, i + 1, 0))
    var deep = budgeted_shortest_path(
        30001, chain, List[Int](length=30000, fill=0), 0, 30000, 0
    )
    assert_equal(deep.settled_labels, 30001)
    assert_equal(deep.peak_pending, 1)
    assert_equal(len(deep.edge_indices), 30000)


def test_rejections_before_search() raises:
    for n in [Int.min, -1, 0, Int.max]:
        with assert_raises():
            _ = budgeted_shortest_path(n, [], [], 0, 0, 0)
    for v in [Int.min, -1, 2, Int.max]:
        with assert_raises():
            _ = budgeted_shortest_path(2, [], [], 0, v, 1)
        with assert_raises():
            _ = budgeted_shortest_path(2, [], [], v, 0, 1)
        with assert_raises():
            _ = budgeted_shortest_path(2, [E(v, 0, 1)], [1], 0, 0, 2)
    with assert_raises():
        _ = budgeted_shortest_path(2, [E(1, 1, -1)], [0], 0, 0, 0)
    with assert_raises():
        _ = budgeted_shortest_path(2, [], [1], 0, 1, 0)
    with assert_raises():
        _ = budgeted_shortest_path(2, [E(1, 1, 1)], [], 0, 1, 0)
    with assert_raises():
        _ = budgeted_shortest_path(2, [E(1, 1, 1)], [-1], 0, 1, 0)
    with assert_raises():
        _ = budgeted_shortest_path(2, [], [], 0, 1, -1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
