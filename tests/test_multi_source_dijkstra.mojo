from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    MultiSourceDijkstra,
    WeightedEdge,
    dijkstra,
    IndexedDijkstraQueue,
)

comptime E = WeightedEdge


def _check(
    mut work: MultiSourceDijkstra, n: Int, edges: List[E], sources: List[Int]
) raises:
    # The super-source determines costs. Independent full-edge passes
    # per source on small weights determine both costs and ownership.
    var augmented = edges.copy()
    var best = List[Int64](length=n, fill=-1)
    var owner = List[Int](length=n, fill=-1)
    for s in sources:
        augmented.append(E(n, s, 0))
        var d = List[Int64](length=n, fill=-1)
        d[s] = 0
        for _ in range(n - 1):
            for e in edges:
                if d[e.source] >= 0:
                    var cand = d[e.source] + e.weight
                    if d[e.destination] == -1 or d[e.destination] > cand:
                        d[e.destination] = cand
        for i in range(n):
            if d[i] != -1 and (best[i] == -1 or d[i] < best[i]):
                owner[i] = s
                best[i] = d[i]
    var expected = dijkstra(n + 1, augmented, n)
    work.search(sources)
    ref result = work.result()
    assert_equal(result.distances, best)
    assert_equal(result.owners, owner)
    for v in range(n):
        assert_equal(result.distances[v], expected.distances[v])
        var path = result.edge_path_to(v)
        if owner[v] == -1 or owner[v] == v:
            assert_equal(result.parents[v], -1)
            assert_equal(result.parent_edges[v], -1)
            assert_equal(len(path), 0)
            continue
        assert_true(0 < len(path) < n)
        var at = owner[v]
        var total = Int64(0)
        var seen = List[Bool](length=n, fill=False)
        seen[at] = True
        for i in path:
            assert_true(0 <= i < len(edges))
            var u = edges[i].destination
            assert_equal(edges[i].source, at)
            assert_true(not seen[u])
            seen[u] = True
            assert_equal(result.parents[u], at)
            assert_equal(result.parent_edges[u], i)
            assert_equal(result.owners[u], owner[v])
            total += edges[i].weight
            assert_equal(total, best[u])
            at = u
        assert_equal(at, v)


def test_all_ternary_digraphs_and_reuse() raises:
    var lists: List[List[Int]] = [
        [],
        [0],
        [1],
        [2],
        [0, 2],
        [2, 0],
        [1, 1, 2],
        [2, 1, 0],
        [0, 1, 2],
    ]
    for code in range(729):
        var edges = List[E]()
        var bits = code
        for u in range(3):
            for v in range(3):
                if u == v:
                    continue
                var w = bits % 3
                if w:
                    edges.append(E(u, v, Int64(w - 1)))
                bits //= 3
        var workspace = MultiSourceDijkstra(3, edges)
        for starts in lists:
            _check(workspace, 3, edges, starts)


def test_multigraph_witnesses_and_source_order() raises:
    var s = UInt64(3701)
    for n in range(1, 36):
        var edges = List[E]()
        for _ in range(n * 6):
            s = s * 6364136223846793005 + 1442695040888963407
            var u = Int(s >> 32) % n
            var v = Int(s >> 16) % n
            edges.append(E(u, v, Int64(s % 7)))
        var workspace = MultiSourceDijkstra(n, edges)
        for i in range(n):
            _check(workspace, n, edges, [i, n - 1 - i, i, 0, n // 2])
    var ties: List[E] = [
        E(1, 0, 0),
        E(0, 1, 0),
        E(1, 2, 3),
        E(0, 2, 3),
        E(0, 2, 3),
        E(2, 3, 0),
        E(3, 2, 0),
    ]
    var w = MultiSourceDijkstra(5, ties)
    ties.clear()
    w.search([1, 0])
    var saved = w.result().copy()
    assert_equal(saved.edge_path_to(3), [2, 5])
    assert_equal(saved.edge_path_to(0), [0])
    w.search([0, 1])
    assert_equal(w.result().edge_path_to(3), [3, 5])
    assert_equal(saved.owners, [1, 1, 1, 1, -1])
    var repeats = List[Int](length=65537, fill=1)
    repeats.append(0)
    w.search(repeats)
    assert_equal(w.result().parent_edges, saved.parent_edges)
    saved.parents[3] = 3
    with assert_raises():
        _ = saved.edge_path_to(3)


def test_checked_overflow_and_failure_atomicity() raises:
    var m = Int64.max
    var work = MultiSourceDijkstra(
        5, [E(0, 1, m), E(1, 2, 1), E(3, 2, m), E(1, 4, 0)]
    )
    assert_equal(work.result().owners, [-1, -1, -1, -1, -1])
    work.search([0, 3])
    var costs: List[Int64] = [0, m, m, 0, m]
    assert_equal(work.result().distances, costs)
    assert_equal(work.result().edge_path_to(4), [0, 3])
    var prior = work.result().copy()
    for _ in range(3):
        with assert_raises():
            work.search([0])
        assert_equal(work.result().distances, prior.distances)
        assert_equal(work.result().parent_edges, prior.parent_edges)
        for v in [Int.min, -1, 5, Int.max]:
            with assert_raises():
                work.search([0, 1, v])
            with assert_raises():
                _ = work.result().edge_path_to(v)
            assert_equal(work.result().owners, prior.owners)
        work.search([])
        assert_equal(work.result().owners, [-1, -1, -1, -1, -1])
        work.search([0, 3])
        assert_equal(work.result().parents, prior.parents)
    var alt = MultiSourceDijkstra(
        4, [E(0, 1, m), E(0, 2, m), E(1, 3, 1), E(2, 3, 0)]
    )
    alt.search([0])
    assert_equal(alt.result().edge_path_to(3), [1, 3])
    var empty = MultiSourceDijkstra(0, [])
    _check(empty, 0, [], [])
    with assert_raises():
        empty.search([0])
    for n in [Int.min, -1, Int.max]:
        with assert_raises():
            _ = MultiSourceDijkstra(n, [])
    for bad in [E(0, 2, 0), E(-1, 0, 3), E(1, 1, -1)]:
        with assert_raises():
            _ = MultiSourceDijkstra(2, [E(0, 0, 0), bad.copy()])


def test_long_zero_chain_and_full_frontier() raises:
    var n = 32769
    var e = List[E]()
    var sources = List[Int]()
    for i in range(n):
        sources.append(i)
        if i:
            e.append(E(i - 1, i, 0))
    var work = MultiSourceDijkstra(n, e)
    work.search(sources)
    var path = work.result().edge_path_to(n - 1)
    assert_equal(len(path), n - 1)
    for i in range(n - 1):
        assert_equal(path[i], i)
    sources.reverse()
    work.search(sources)
    for i in range(n):
        assert_equal(work.result().owners[i], i)
        assert_equal(work.result().parent_edges[i], -1)
    work.search([0])
    assert_equal(work.result().edge_path_to(n - 1), path)


def test_compact_snapshot() raises:
    var values = List[E](capacity=65537)
    values.append(E(0, 1, 1))
    values.append(E(1, 2, 1))
    values.append(E(0, 2, 3))
    var work = MultiSourceDijkstra(3, values)
    values.clear()
    work.search([0])
    assert_equal(work.result().distances[2], 2)
    assert_true(work._edges.capacity() <= 8)


def _shaped(shape: Int, n: Int) -> List[WeightedEdge]:
    # Shape zero is a random multigraph with zero weights. Shape one makes
    # each spine vertex decrease every later key, the binary heap's worst case.
    var edges = List[WeightedEdge]()
    if shape:
        for u in range(n):
            if u + 1 < n:
                edges.append(WeightedEdge(u, u + 1, 1))
            for v in range(n - 1, u + 1, -1):
                edges.append(
                    WeightedEdge(u, v, Int64(3 * n * n - 2 * n * u - v))
                )
        return edges^
    var state = UInt64(n + 977)
    for _ in range(4 * n):
        state = state * 6364136223846793005 + 1442695040888963407
        var u = Int((state >> 33) % UInt64(n))
        var v = Int((state >> 17) % UInt64(n))
        edges.append(WeightedEdge(u, v, Int64((state >> 48) % 6)))
    return edges^


def test_queue_choice_and_reuse() raises:
    for shape in range(2):
        for n in [1, 2, 3, 17, 90]:
            var edges = _shaped(shape, n)
            var a = MultiSourceDijkstra(n, edges)
            var b = MultiSourceDijkstra[IndexedDijkstraQueue](n, edges)
            for i in range(n):
                var sources: List[Int] = [i, n - 1 - i, n // 2]
                a.search(sources)
                b.search(sources)
                assert_equal(a.result().distances, b.result().distances)
                assert_equal(a.result().owners, b.result().owners)
                assert_equal(a.result().parent_edges, b.result().parent_edges)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
