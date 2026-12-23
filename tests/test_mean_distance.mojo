from std.testing import TestSuite, assert_equal, assert_true
from datastructures import (
    SimpleUndirectedGraph,
    UndirectedEdge,
    AdjacencyListGraph,
    MeanDistance,
    mean_distance,
)


def _make(n: Int, mask: Int) raises -> SimpleUndirectedGraph:
    var edges = List[UndirectedEdge]()
    var bit = 1
    for i in range(n):
        for j in range(i):
            if mask & bit:
                edges.append(UndirectedEdge(i, j))
                edges.append(UndirectedEdge(j, i))
            bit <<= 1
    return SimpleUndirectedGraph(n, edges)


def _close(mut dist: List[Int], n: Int):
    for k in range(n):
        for i in range(n):
            for j in range(n):
                dist[i * n + j] = min(
                    dist[i * n + j], dist[i * n + k] + dist[k * n + j]
                )


def _matrix(g: SimpleUndirectedGraph) raises -> List[Int]:
    var n = g.vertex_count()
    var dist = List[Int](length=n * n, fill=n + 1)
    for i in range(n):
        dist[i * n + i] = 0
        for j in g.neighbors(i):
            dist[i * n + j] = 1
    _close(dist, n)
    return dist^


def _check(
    n: Int,
    dist: List[Int],
    directed: Bool,
    r: MeanDistance,
    strict: MeanDistance,
) raises:
    var count = 0
    var total = 0
    var possible = 0
    for i in range(n):
        for j in range(n):
            if i == j or (not directed and j < i):
                continue
            possible += 1
            if dist[i * n + j] < n:
                count += 1
                total += dist[i * n + j]
    assert_equal(Int(r.reachable), count)
    assert_equal(Int(r.possible), possible)
    assert_equal(Int(r.total), total)
    assert_true(strict.reachable == r.reachable and strict.total == r.total)
    assert_true(Bool(r.mean) == (count > 0))
    assert_true(Bool(strict.mean) == (count > 0 and possible == count))
    if count:
        assert_true(
            abs(r.mean.value() - Float64(total) / Float64(count)) <= 1e-14
        )
        if possible == count:
            assert_equal(r.mean.value(), strict.mean.value())


def test_undirected() raises:
    for n in range(6):
        for mask in range(1 << (n * (n - 1) // 2)):
            var g = _make(n, mask)
            _check(
                n, _matrix(g), False, mean_distance(g), mean_distance(g, True)
            )


def test_directed() raises:
    for n in range(5):
        for mask in range(1 << (n * (n - 1))):
            var g = AdjacencyListGraph(n)
            var d = List[Int](length=n * n, fill=n + 1)
            var bit = 1
            for i in range(n):
                g.add_edge(i, i)
                d[i * n + i] = 0
                for j in range(n):
                    if i == j:
                        continue
                    if mask & bit:
                        d[i * n + j] = 1
                        g.add_edge(i, j)
                        g.add_edge(i, j)
                    bit <<= 1
            _close(d, n)
            _check(
                n, d, True, mean_distance(g), mean_distance(g.to_csr(), True)
            )


def test_reachable_pair_weighting() raises:
    var g = SimpleUndirectedGraph(
        6, [UndirectedEdge(0, 1), UndirectedEdge(1, 2), UndirectedEdge(3, 4)]
    )
    var r = mean_distance(g)
    assert_equal(r.mean.value(), 1.25)
    assert_true(not mean_distance(g, True).mean)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
