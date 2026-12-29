"""Compare every candidate with all-pairs counts independent of Brandes."""

from std.math import inf, nan
from std.testing import TestSuite, assert_equal, assert_raises, assert_true

from datastructures import (
    BetweennessCut,
    UndirectedEdge,
    betweenness_clustering,
)

comptime E = UndirectedEdge


def _paths(
    n: Int, edges: List[E], active: List[Int]
) -> Tuple[List[Int], List[Int]]:
    # Floyd-Warshall with counts and a unique largest internal vertex.
    var dist = List[Int](length=n * n, fill=n + 1)
    var ways = List[Int](length=n * n, fill=0)
    for v in range(n):
        dist[v * n + v] = 0
        ways[v * n + v] = 1
    for i in active:
        var a = edges[i].u
        var b = edges[i].v
        if a != b:
            dist[a * n + b] = 1
            dist[b * n + a] = 1
            ways[a * n + b] += 1
            ways[b * n + a] += 1
    for k in range(n):
        for i in range(n):
            for j in range(n):
                if i == k or j == k:
                    continue
                var candidate = dist[i * n + k] + dist[k * n + j]
                if candidate < dist[i * n + j]:
                    dist[i * n + j] = candidate
                    ways[i * n + j] = 0
                if candidate == dist[i * n + j]:
                    ways[i * n + j] += ways[i * n + k] * ways[k * n + j]
    return (dist^, ways^)


def _score(n: Int, e: E, dist: List[Int], ways: List[Int]) -> Float64:
    var total = Float64(0)
    for s in range(n):
        for t in range(s + 1, n):
            if ways[s * n + t] == 0:
                continue
            for side in range(2):
                var a = e.u if side else e.v
                var b = e.v if side else e.u
                if dist[s * n + a] + 1 + dist[b * n + t] == dist[s * n + t]:
                    total += Float64(
                        ways[s * n + a] * ways[b * n + t]
                    ) / Float64(ways[s * n + t])
    return total


def _verify(n: Int, edges: List[E], limit: Int) raises:
    var pending = List[Int](length=len(edges), fill_with=lambda i: i)
    var accepted = List[BetweennessCut]()
    var calls = 0

    def check(
        cut: BetweennessCut, ids: List[Int]
    ) raises {n, edges, limit, mut pending, mut accepted, mut calls} -> Bool:
        calls += 1
        assert_equal(ids, pending)
        var dist, ways = _paths(n, edges, ids)
        var position = -1
        var best = Float64(-1)
        for i in range(len(ids)):
            var score = _score(n, edges[ids[i]], dist, ways)
            best = max(best, score)
            if cut.edge_id == ids[i]:
                position = i
                assert_true(abs(score - cut.score) < 1e-12)
        assert_true(position >= 0)
        assert_true(abs(cut.score - best) < 1e-12)
        if len(accepted) == limit:
            return True
        _ = pending.pop(position)
        accepted.append(cut)
        return False

    var result = betweenness_clustering(n, edges, stop_when=check)
    assert_equal(calls, min(len(edges), limit + 1))
    assert_equal(len(result.cuts), len(accepted))
    for i in range(len(accepted)):
        assert_equal(result.cuts[i].edge_id, accepted[i].edge_id)
        assert_equal(result.cuts[i].score, accepted[i].score)
    assert_equal(result.remaining, pending)
    var reach = _paths(n, edges, pending)
    for u in range(n):
        for v in range(n):
            assert_equal(
                result.labels[u] == result.labels[v], reach[1][u * n + v] > 0
            )


def test_all_short_multigraph_traces() raises:
    _verify(0, [], 0)
    _verify(5, [], 1)
    for code in range(729):
        var edges = List[E]()
        var x = code
        for v in range(4):
            for u in range(v):
                for i in range(x % 3):
                    edges.append(E(u, v) if i else E(v, u))
                x //= 3
        if code % 2:
            edges.append(E(0, 0))
        _verify(5, edges, code % (len(edges) + 1))
        _verify(5, edges, len(edges))


def test_threshold_ties_and_recomputation() raises:
    var cycle: List[E] = [E(0, 1), E(1, 2), E(2, 3), E(3, 0)]
    var none = betweenness_clustering(5, cycle, threshold=2.1)
    assert_equal(len(none.cuts), 0)
    assert_equal(none.labels, [0, 0, 0, 0, 1])
    var two = betweenness_clustering(5, cycle, threshold=2)
    assert_equal(len(two.cuts), 2)
    assert_equal(two.cuts[0].edge_id, 0)
    assert_equal(two.cuts[0].score, 2)
    assert_equal(two.cuts[1].edge_id, 2)
    assert_equal(two.cuts[1].score, 4)
    assert_equal(two.remaining, [1, 3])
    assert_equal(two.labels, [0, 1, 1, 0, 2])
    var all_edges = betweenness_clustering(
        2, [E(0, 0), E(1, 0), E(0, 1)], threshold=0
    )
    for i in range(3):
        assert_equal(all_edges.cuts[i].edge_id, (i + 1) % 3)
    assert_equal(all_edges.cuts[0].score, 0.5)
    assert_equal(all_edges.cuts[1].score, 1)
    assert_equal(all_edges.cuts[2].score, 0)
    assert_equal(len(all_edges.remaining), 0)


def test_failure_boundaries() raises:
    for t in [Float64(-1), inf[.float64](), nan[.float64]()]:
        with assert_raises():
            _ = betweenness_clustering(0, [], threshold=t)
    var events = List[Int]()

    def fail(cut: BetweennessCut, ids: List[Int]) raises {mut events} -> Bool:
        events.append(cut.edge_id)
        if len(ids) == 2:
            raise Error("sink failure")
        return False

    with assert_raises():
        _ = betweenness_clustering(-1, [], stop_when=fail)
    with assert_raises():
        _ = betweenness_clustering(2, [E(2, 0)], stop_when=fail)
    var overflow = List[E]()
    for i in range(64):
        overflow.append(E(i, i + 1))
        overflow.append(E(i, i + 1))
    with assert_raises():
        _ = betweenness_clustering(65, overflow, stop_when=fail)
    assert_equal(len(events), 0)
    var chain: List[E] = [E(0, 1), E(1, 2), E(2, 3)]
    with assert_raises():
        _ = betweenness_clustering(4, chain, stop_when=fail)
    assert_equal(events, [1, 0])
    assert_equal(len(chain), 3)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
