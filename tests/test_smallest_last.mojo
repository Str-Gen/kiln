from std.testing import TestSuite, assert_equal, assert_true
from datastructures import (
    SimpleUndirectedGraph,
    UndirectedEdge,
    core_numbers,
    smallest_last_order,
)

comptime E = UndirectedEdge


def _check(g: SimpleUndirectedGraph) raises:
    var n = g.vertex_count()
    var result = smallest_last_order(g)
    assert_equal(len(result.order), n)
    assert_equal(len(result.removal_degree), n)
    var live = List[Bool](length=n, fill=True)
    var best = 0
    var witness = n
    for i in range(n - 1, -1, -1):
        var u = result.order[i]
        assert_true(0 <= u < n and live[u])
        var lowest = n
        for v in range(n):
            if live[v]:
                var degree = 0
                for other in g.neighbors(v):
                    degree += Int(live[other])
                lowest = min(lowest, degree)
                if v == u:
                    assert_equal(result.removal_degree[v], degree)
        assert_equal(result.removal_degree[u], lowest)
        if lowest > best:
            witness = i + 1
            best = lowest
        live[u] = False
    assert_equal(result.degeneracy, best)
    assert_equal(result.witness_size, witness)
    var k = 0
    for value in core_numbers(g):
        k = max(k, value)
    assert_equal(k, best)
    var again = smallest_last_order(g)
    assert_equal(result.order, again.order)
    for i in range(n):
        live[i] = False
    for i in range(witness):
        live[result.order[i]] = True
    for v in range(n):
        if live[v]:
            var degree = 0
            for other in g.neighbors(v):
                degree += Int(live[other])
            assert_true(degree >= best)


def test_all_simple_graphs() raises:
    for n in range(7):
        for mask in range(1 << (n * (n - 1) // 2)):
            var edges = List[E]()
            var bit = 0
            for u in range(n):
                for v in range(u):
                    if mask & (1 << bit):
                        edges.append(E(u, v))
                    bit += 1
            _check(SimpleUndirectedGraph(n, edges))


def test_ties_and_reinsertions() raises:
    var s = UInt64(3401)
    for run in range(80):
        var n = 23 + run % 23
        var edges = List[E]()
        for i in range(run * 5):
            s = s * 6364136223846793005 + 1442695040888963407
            var u = Int(s >> 32) % n
            var v = (u + 1 + Int(s >> 17) % (n - 1)) % n
            edges.append(E(u, v))
        _check(SimpleUndirectedGraph(n, edges))
        edges.reverse()
        _check(SimpleUndirectedGraph(n, edges))


def test_dense_witness_after_long_tail() raises:
    var e = List[E]()
    for i in range(32):
        for j in range(i):
            e.append(E(i, j))
    for i in range(32, 32768):
        e.append(E(i - 1, i))
    var result = smallest_last_order(SimpleUndirectedGraph(32769, e))
    assert_equal(result.witness_size, 32)
    assert_equal(result.degeneracy, 31)
    for i in range(32):
        assert_true(result.order[i] < 32)
    for i in range(32, 32768):
        assert_equal(result.removal_degree[i], 1)
    assert_equal(result.removal_degree[32768], 0)
    var copy = result.copy()
    result.order.clear()
    assert_equal(len(copy.order), 32769)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
