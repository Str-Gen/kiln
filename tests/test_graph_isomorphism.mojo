from std.collections import Set
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    AdjacencyListGraph,
    CSRGraph,
    IsomorphismStatus,
    graph_isomorphism,
)

comptime Status = IsomorphismStatus
comptime Arc = Tuple[Int, Int]


def _matrix(n: Int, arcs: List[Arc]) -> List[Int]:
    var a = List[Int](length=n * n, fill=0)
    for e in arcs:
        a[e[0] * n + e[1]] += 1
    return a^


def _matches(a: List[Int], b: List[Int], p: List[Int]) -> Bool:
    var n = len(p)
    for u in range(n):
        for v in range(n):
            if a[u * n + v] != b[p[u] * n + p[v]]:
                return False
    return True


def _brute(a: List[Int], b: List[Int], n: Int) -> Bool:
    var count = 1
    for i in range(1, n + 1):
        count *= i
    for k in range(count):
        var take = k
        var left = List[Int]()
        for i in range(n):
            left.append(i)
        var p = List[Int]()
        for r in range(n, 0, -1):
            p.append(left.pop(take % r))
            take //= r
        if _matches(a, b, p):
            return True
    return False


def _check(
    n: Int, left: List[Arc], right: List[Arc], *, budgets: Bool = False
) raises:
    var a = _matrix(n, left)
    var b = _matrix(n, right)
    var exists = _brute(a, b, n)
    var g = CSRGraph(n, left)
    var h = AdjacencyListGraph(n)
    for e in right:
        h.add_edge(e[0], e[1])
    var r = graph_isomorphism(g, h, max_trials=Int.max)
    if exists:
        assert_equal(r.status, Status.isomorphic)
        assert_equal(len(r.mapping), n)
        var seen = Set[Int]()
        for v in r.mapping:
            assert_true(0 <= v < n)
            seen.add(v)
        assert_equal(len(seen), n)
        assert_true(_matches(a, b, r.mapping))
    else:
        assert_equal(r.status, Status.different)
        assert_equal(len(r.mapping), 0)
    if budgets:
        for i in range(r.trials):
            var stopped = graph_isomorphism(g, h, max_trials=i)
            assert_equal(stopped.status, Status.exhausted)
            assert_equal(len(stopped.mapping), 0)
            assert_equal(stopped.trials, i)
        for k in [r.trials, r.trials + 1]:
            var done = graph_isomorphism(g, h, max_trials=k)
            assert_equal(done.status, r.status)
            assert_equal(done.trials, r.trials)
            assert_equal(done.mapping, r.mapping)


def _arcs(n: Int, mask: Int) -> List[Arc]:
    var a = List[Arc]()
    for i in range(n * n):
        if mask & (1 << i):
            a.append((i // n, i % n))
    return a^


def test_all_pairs_including_loops() raises:
    for n in range(4):
        for i in range(1 << (n * n)):
            var left = _arcs(n, i)
            for j in range(1 << (n * n)):
                _check(n, left, _arcs(n, j))


def test_regular_components_and_trial_limits() raises:
    var ring = List[Arc]()
    var two = List[Arc]()
    var relabeled = List[Arc]()
    var ids: List[Int] = [5, 2, 4, 0, 3, 1]
    for i in range(6):
        var v = (i + 1) % 6
        var w = i // 3 * 3 + (i + 1) % 3
        ring.append((i, v))
        ring.append((v, i))
        relabeled.append((ids[v], ids[i]))
        relabeled.append((ids[i], ids[v]))
        two.append((i, w))
        two.append((w, i))
    _check(6, ring, two, budgets=True)
    _check(6, two, ring, budgets=True)
    _check(6, ring, relabeled, budgets=True)
    _check(6, two, two, budgets=True)
    _check(0, [], [], budgets=True)
    _check(4, [], [], budgets=True)


def test_multiplicity_and_direction() raises:
    var s = UInt64(4601)
    for r in range(160):
        var n = 1 + r % 6
        var a = List[Arc]()
        var b = List[Arc]()
        for j in range(1 + r % 23):
            s = s * 6364136223846793005 + 1442695040888963407
            var u = Int(s >> 32) % n
            var v = Int(s >> 24) % n
            a.append((u, v))
            b.append((n - 1 - u, n - 1 - v))
        _check(n, a, b)
        b[0] = (b[0][1], b[0][0])
        _check(n, a, b)
    # Same in/out degrees, two parallel cycles vs. a bidirected triangle.
    _check(
        3,
        [(0, 1), (0, 1), (1, 2), (1, 2), (2, 0), (2, 0)],
        [(0, 1), (1, 0), (1, 2), (2, 1), (0, 2), (2, 0)],
        budgets=True,
    )


def test_bounds_stack_and_ownership() raises:
    var g = AdjacencyListGraph(32769)
    for i in range(32768):
        g.add_edge(i + 1, i)
    var r = graph_isomorphism(g, g, max_trials=65538)
    assert_equal(r.status, Status.isomorphic)
    assert_true(r.trials <= 65538)
    g.add_edge(0, 0)
    for i in range(32769):
        assert_equal(r.mapping[i], i)
    var empty = CSRGraph(0, [])
    assert_equal(
        graph_isomorphism(g, empty, max_trials=0).status, Status.different
    )
    with assert_raises():
        _ = graph_isomorphism(empty, empty, max_trials=-1)


def test_undo_across_components_and_with_isolates() raises:
    var a: List[Arc] = [(0, 1), (1, 2), (2, 0), (3, 4), (4, 5), (5, 6), (6, 3)]
    var b: List[Arc] = [(0, 1), (1, 2), (2, 3), (3, 0), (4, 5), (5, 6), (6, 4)]
    _check(7, a, b, budgets=True)
    b[6] = (6, 3)
    _check(7, a, b, budgets=True)
    var g = CSRGraph(32769, [])
    var done = graph_isomorphism(g, g, max_trials=32769)
    assert_equal(done.status, Status.isomorphic)
    assert_equal(done.trials, 32769)
    for i in range(32769):
        assert_equal(done.mapping[i], i)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
