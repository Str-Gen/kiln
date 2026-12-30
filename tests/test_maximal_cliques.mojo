from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    SimpleUndirectedGraph,
    UndirectedEdge,
    maximal_cliques,
    CliqueSearchStatus,
)

comptime E = UndirectedEdge
comptime Status = CliqueSearchStatus


def _model(adj: List[Int]) -> List[Int]:
    var n = len(adj)
    var ans = List[Int]()
    for subset in range(1, 1 << n):
        var valid = True
        for v in range(n):
            var bit = 1 << v
            if subset & bit:
                if (adj[v] & subset) != subset - bit:
                    valid = False
            elif (adj[v] & subset) == subset:
                valid = False
        if valid:
            ans.append(subset)
    return ans^


def test_all_subsets_and_uniqueness() raises:
    for n in range(7):
        for mask in range(1 << (n * (n - 1) // 2)):
            var edges = List[E]()
            var adj = List[Int](length=n, fill=0)
            var bit = 0
            for v in range(n):
                for u in range(v):
                    if mask & (1 << bit):
                        edges.append(E(v, u))
                        adj[u] |= 1 << v
                        adj[v] |= 1 << u
                    bit += 1
            var expected = _model(adj)
            var g = SimpleUndirectedGraph(n, edges)
            var actual = List[Int]()

            def emit(c: List[Int]) {mut actual, imm n} -> Bool:
                var bits = 0
                for u in c:
                    if u < 0 or u >= n or bits & (1 << u):
                        return False
                    bits |= 1 << u
                actual.append(bits)
                return True

            var search = maximal_cliques(g, emit, max_states=1 << n)
            assert_equal(search.status, Status.complete)
            assert_equal(search.reported, len(expected))
            assert_true(search.states <= 1 << n)
            sort(actual)
            assert_equal(actual, expected)


def _multipartite(p: Int) raises -> SimpleUndirectedGraph:
    var edges = List[E]()
    for v in range(3 * p):
        for u in range(3 * (v // 3)):
            edges.append(E(u, v))
    return SimpleUndirectedGraph(3 * p, edges)


def test_all_cancellation_and_budget_prefixes() raises:
    var g = _multipartite(4)
    var all = List[List[Int]]()

    def save(c: List[Int]) {mut all} -> Bool:
        all.append(c.copy())
        return True

    var result = maximal_cliques(g, save, max_states=Int.max)
    assert_equal(result.status, Status.complete)
    assert_equal(len(all), 81)
    for stop in range(1, len(all) + 1):
        var got = List[List[Int]]()

        def cancel(c: List[Int]) {mut got, imm stop} -> Bool:
            got.append(c.copy())
            return len(got) != stop

        var limited = maximal_cliques(g, cancel, max_states=result.states)
        assert_equal(limited.status, Status.cancelled)
        assert_equal(limited.reported, stop)
        assert_equal(len(got), stop)
        for i in range(stop):
            assert_equal(got[i], all[i])
    for budget in range(result.states + 1):
        var prefix = List[List[Int]]()

        def keep(c: List[Int]) {mut prefix} -> Bool:
            prefix.append(c.copy())
            return True

        var answer = maximal_cliques(g, keep, max_states=budget)
        assert_equal(answer.states, budget)
        assert_equal(answer.reported, len(prefix))
        assert_equal(
            answer.status,
            Status.complete if budget == result.states else Status.exhausted,
        )
        for i in range(len(prefix)):
            assert_equal(prefix[i], all[i])


def test_large_clique_and_tiny_budgets() raises:
    var edges = List[E]()
    for u in range(128):
        for v in range(u):
            edges.append(E(u, v))
    var g = SimpleUndirectedGraph(128, edges)
    var width = 0

    def count(c: List[Int]) {mut width} -> Bool:
        width = len(c)
        return True

    var result = maximal_cliques(g, count, max_states=129)
    assert_equal(result.status, Status.complete)
    assert_equal(result.reported, 1)
    assert_equal(width, 128)
    var huge = _multipartite(20)
    var partial = maximal_cliques(huge, count, max_states=10)
    assert_equal(partial.status, Status.exhausted)
    assert_equal(partial.reported, 0)
    assert_equal(width, 128)
    var empty = SimpleUndirectedGraph(0, [])
    assert_equal(
        maximal_cliques(empty, count, max_states=0).status, Status.complete
    )
    with assert_raises():
        _ = maximal_cliques(empty, count, max_states=-1)
    var isolates = SimpleUndirectedGraph(8192, [])
    assert_equal(
        maximal_cliques(isolates, count, max_states=1).status, Status.exhausted
    )
    assert_equal(width, 128)


def _plain(adj: List[Int], r: Int, var p: Int, var x: Int, mut out: List[Int]):
    # Bron-Kerbosch over machine words, without a pivot or an order.
    if p == 0 and x == 0 and r:
        out.append(r)
    for v in range(len(adj)):
        var bit = 1 << v
        if p & bit:
            _plain(adj, r | bit, p & adj[v], x & adj[v], out)
            p ^= bit
            x |= bit


def test_random_graphs_against_plain_search() raises:
    var state = UInt64(17)
    for n in [9, 16, 25, 40, 60]:
        for rate in [3, 10, 25, 45]:
            var edges = List[E]()
            var adj = List[Int](length=n, fill=0)
            for v in range(n):
                for u in range(v):
                    state = state * 6364136223846793005 + 1442695040888963407
                    # A few hubs make degrees far exceed the degeneracy.
                    if Int((state >> 33) % 100) < rate or (
                        u < 2 and v % 3 != u
                    ):
                        edges.append(E(u, v))
                        adj[u] |= 1 << v
                        adj[v] |= 1 << u
            var expected = List[Int]()
            _plain(adj, 0, (1 << n) - 1, 0, expected)
            var actual = List[Int]()

            def emit(c: List[Int]) {mut actual} -> Bool:
                var bits = 0
                for u in c:
                    bits |= 1 << u
                actual.append(bits)
                return True

            var result = maximal_cliques(
                SimpleUndirectedGraph(n, edges), emit, max_states=Int.max
            )
            assert_equal(result.status, Status.complete)
            sort(expected)
            sort(actual)
            assert_equal(actual, expected)


def test_sparse_states_follow_degeneracy() raises:
    # A wheel around a hub has degeneracy three. Every state beyond the
    # root belongs to a triangle found from its first peeled vertex.
    var n = 4097
    var edges = List[E]()
    for u in range(1, n):
        edges.append(E(0, u))
        edges.append(E(u, u % (n - 1) + 1))
    var widths = 0

    def count(c: List[Int]) {mut widths} -> Bool:
        widths += len(c)
        return True

    var g = SimpleUndirectedGraph(n, edges)
    var result = maximal_cliques(g, count, max_states=Int.max)
    assert_equal(result.status, Status.complete)
    assert_equal(result.reported, n - 1)
    assert_equal(widths, 3 * (n - 1))
    assert_true(result.states <= 8 * n)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
