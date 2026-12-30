from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import (
    AdjacencyListGraph,
    CSRGraph,
    DirectedGraph,
    directed_cycles,
    CycleSearchStatus,
)

comptime Status = CycleSearchStatus


def _orders() -> List[Tuple[Int, Int]]:
    # All words of lengths 1..4 over digits 0..3, filtered independently
    # of any adjacency. Each becomes a required arc mask and base-5 ID.
    var orders = List[Tuple[Int, Int]]()
    for length in range(1, 5):
        for code in range(1 << (2 * length)):
            var seen = 0
            var arcs = 0
            var label = 0
            var prev = code & 3
            for i in range(length):
                var u = (code >> (2 * i)) & 3
                if u < (code & 3) or seen & (1 << u):
                    label = -1
                    break
                seen |= 1 << u
                if i:
                    arcs |= 1 << (prev * 4 + u)
                prev = u
                label = 5 * label + u + 1
            if label >= 0:
                arcs |= 1 << (prev * 4 + (code & 3))
                orders.append((arcs, label))
    return orders^


def test_all_looped_four_vertex_graphs() raises:
    var orders = _orders()
    assert_equal(len(orders), 24)
    for mask in range(65536):
        var g = AdjacencyListGraph(4)
        for i in range(15, -1, -1):
            if mask & (1 << i):
                g.add_edge(i // 4, i % 4)
                if i % 3 == 0:
                    g.add_edge(i // 4, i % 4)
        var expected = List[Int]()
        for arcs, label in orders:
            if arcs & mask == arcs:
                expected.append(label)
        var actual = List[Int]()

        def collect(path: List[Int]) {mut actual} -> Bool:
            var id = 0
            for u in path:
                id = 5 * id + u + 1
            actual.append(id)
            return True

        var outcome = directed_cycles(g, collect, max_steps=Int.max)
        assert_equal(outcome.status, Status.complete)
        assert_equal(outcome.reported, len(expected))
        sort(expected)
        sort(actual)
        assert_equal(actual, expected)


def test_all_step_limits_and_cancellations() raises:
    var g = AdjacencyListGraph(6)
    for i in range(5):
        for j in range(5):
            if i != 1 or j % 2 == 0:
                g.add_edge(i, j)
    g.add_edge(4, 5)
    var rows = List[List[Int]]()

    def save(c: List[Int]) {mut rows} -> Bool:
        rows.append(c.copy())
        return True

    var full = directed_cycles(g, save, max_steps=Int.max)
    assert_equal(full.status, Status.complete)
    assert_true(full.reported > 45)
    for i in range(1, len(rows) + 1):
        var prefix = List[List[Int]]()

        def stop(c: List[Int]) {mut prefix, imm i} -> Bool:
            prefix.append(c.copy())
            return len(prefix) < i

        var result = directed_cycles(g, stop, max_steps=full.steps)
        assert_equal(result.status, Status.cancelled)
        assert_equal(result.reported, i)
        for j in range(i):
            assert_equal(prefix[j], rows[j])
    var previous = 0
    for limit in range(full.steps + 1):
        var got = List[List[Int]]()

        def replay(c: List[Int]) {mut got} -> Bool:
            got.append(c.copy())
            return True

        var limited = directed_cycles(g, replay, max_steps=limit)
        assert_equal(
            limited.status,
            Status.complete if limit == full.steps else Status.exhausted,
        )
        assert_equal(limited.steps, limit)
        assert_true(previous <= limited.reported <= previous + 1)
        previous = limited.reported
        assert_equal(previous, len(got))
        for i in range(previous):
            assert_equal(got[i], rows[i])


def test_depth_dag_and_constrained_branches() raises:
    var n = 65537
    var g = AdjacencyListGraph(n)
    for u in range(n - 1):
        g.add_edge(u, u + 1)
    var count = 0

    def observe(c: List[Int]) {mut count} -> Bool:
        count += len(c)
        return True

    assert_equal(
        directed_cycles(g, observe, max_steps=0).status, Status.complete
    )
    g.add_edge(n - 1, 0)
    var ring = directed_cycles(g, observe, max_steps=n)
    assert_equal(ring.status, Status.complete)
    assert_equal(count, n)
    assert_equal(ring.reported, 1)
    assert_equal(ring.steps, n)
    var many = AdjacencyListGraph(96)
    for i in range(96):
        for j in range(i + 1, 96):
            many.add_edge(i, j)
    # Entering the DAG via 0,1 cannot produce a longer cycle to 0 without
    # revisiting 1. Starting with other successors gives many valid cycles.
    many.add_edge(1, 0)
    many.add_edge(95, 1)
    var short = directed_cycles(many, observe, max_steps=2048)
    assert_equal(short.status, Status.exhausted)
    assert_true(short.steps == 2048)


@fieldwise_init
struct _Bad(DirectedGraph):
    var n: Int
    var d: Int
    var v: Int

    def vertex_count(self) -> Int:
        return self.n

    def out_degree(self, u: Int) raises -> Int:
        return self.d

    def neighbor_at(self, u: Int, i: Int) raises -> Int:
        return self.v


def test_preflight() raises:
    var calls = 0

    def count(c: List[Int]) {mut calls} -> Bool:
        calls += 1
        return True

    var empty = CSRGraph(0, [])
    assert_equal(
        directed_cycles(empty, count, max_steps=0).status, Status.complete
    )
    with assert_raises():
        _ = directed_cycles(empty, count, max_steps=-1)
    for value in [Int.min, -1, Int.max]:
        with assert_raises():
            _ = directed_cycles(_Bad(value, 0, 0), count, max_steps=1)
        with assert_raises():
            _ = directed_cycles(_Bad(2, value, 0), count, max_steps=1)
        with assert_raises():
            _ = directed_cycles(_Bad(2, 1, value), count, max_steps=1)
    assert_equal(calls, 0)


def test_prunes_dead_prefix_and_keeps_csr_order() raises:
    # Through 1, the complete acyclic tail offers 2^92 simple routes
    # to 95. Each would need to revisit 1 to close a cycle to 0.
    var g = AdjacencyListGraph(96)
    for i in range(2, 96):
        for j in range(i + 1, 96):
            g.add_edge(i, j)
    g.add_edge(0, 1)
    g.add_edge(1, 2)
    g.add_edge(95, 1)
    g.add_edge(1, 0)
    var first = List[Int]()

    def stop(c: List[Int]) {mut first} -> Bool:
        first = c.copy()
        return False

    var one = directed_cycles(g.to_csr(), stop, max_steps=5000)
    assert_equal(one.status, Status.cancelled)
    assert_equal(one.reported, 1)
    assert_equal(first, [0, 1])

    var g2 = CSRGraph(
        5, [(1, 3), (3, 1), (1, 2), (2, 1), (1, 3), (1, 1), (0, 4), (4, 4)]
    )
    var all = List[List[Int]]()

    def save(c: List[Int]) {mut all} -> Bool:
        all.append(c.copy())
        return True

    var result = directed_cycles(g2, save, max_steps=100)
    assert_equal(result.status, Status.complete)
    assert_equal(len(all), 4)
    assert_equal(all[0], [1, 3])
    assert_equal(all[1], [1, 2])
    assert_equal(all[2], [1])
    assert_equal(all[3], [4])


def _random_graph(n: Int, arcs: Int, seed: Int) raises -> AdjacencyListGraph:
    var g = AdjacencyListGraph(n)
    var state = UInt64(seed)
    for _ in range(arcs):
        state = state * 6364136223846793005 + 1442695040888963407
        g.add_edge(
            Int((state >> 33) % UInt64(n)), Int((state >> 13) % UInt64(n))
        )
    return g^


def _walks(
    g: AdjacencyListGraph, mut path: List[Int], mut rows: List[List[Int]]
) raises:
    # Plain exhaustive search in neighbor order, without any pruning.
    var u = path[len(path) - 1]
    for i in range(g.out_degree(u)):
        var v = g.neighbor_at(u, i)
        var fresh = v >= path[0]
        for j in range(i):
            fresh = fresh and g.neighbor_at(u, j) != v
        if not fresh:
            continue
        if v == path[0]:
            rows.append(path.copy())
        elif v not in path:
            path.append(v)
            _walks(g, path, rows)
            _ = path.pop()


def test_random_graphs_keep_plain_search_order() raises:
    for n in range(1, 10):
        for seed in range(60):
            var g = _random_graph(n, n + seed % (2 * n + 1), 100 * n + seed)
            var expected = List[List[Int]]()
            for root in range(n):
                var path: List[Int] = [root]
                _walks(g, path, expected)
            var actual = List[List[Int]]()

            def save(c: List[Int]) {mut actual} -> Bool:
                actual.append(c.copy())
                return True

            var result = directed_cycles(g, save, max_steps=Int.max)
            assert_equal(result.reported, len(expected))
            assert_equal(actual, expected)
            var arcs = g.edge_count()
            assert_true(result.steps <= (n + arcs) * 3 * (len(expected) + 1))


def test_steps_stay_linear_per_cycle() raises:
    # A two-cycle whose second vertex first enters a dense acyclic block
    # that returns only to that vertex. A probe per block arc would cost
    # the whole block each time before the first report.
    var width = 60
    var g = AdjacencyListGraph(width + 2)
    for i in range(2, width + 2):
        g.add_edge(1, i)
        for j in range(i + 1, width + 2):
            g.add_edge(i, j)
        g.add_edge(i, 1)
    g.add_edge(1, 0)
    g.add_edge(0, 1)
    var count = 0

    def first(c: List[Int]) {mut count} -> Bool:
        count += 1
        return False

    var one = directed_cycles(g, first, max_steps=Int.max)
    assert_equal(one.status, Status.cancelled)
    assert_true(one.steps <= g.edge_count())
    # A chain of two-cycles needs one refinement per root.
    var n = 2000
    var chain = AdjacencyListGraph(n)
    for i in range(n - 1):
        chain.add_edge(i, i + 1)
        chain.add_edge(i + 1, i)

    def count_all(c: List[Int]) {mut count} -> Bool:
        count += 1
        return True

    count = 0
    var all = directed_cycles(chain, count_all, max_steps=Int.max)
    assert_equal(count, n - 1)
    assert_true(all.steps <= 3 * chain.edge_count() * n)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
