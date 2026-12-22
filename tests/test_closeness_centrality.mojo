from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    UndirectedEdge,
    DirectedGraph,
    CSRGraph,
    AdjacencyListGraph,
    ClosenessScore,
    closeness_centrality,
)

comptime E = UndirectedEdge


def _check(
    n: Int, arcs: List[Tuple[Int, Int]], scores: List[ClosenessScore]
) raises:
    # Unreachable distances use a sentinel larger than any simple path.
    var d = List[Int](length=n * n, fill=n + 1)
    for pair in arcs:
        d[pair[0] * n + pair[1]] = 1
    for i in range(n):
        d[i * n + i] = 0
    for k in range(n):
        for i in range(n):
            for j in range(n):
                d[i * n + j] = min(d[i * n + j], d[i * n + k] + d[k * n + j])
    assert_equal(len(scores), n)
    for u in range(n):
        var count = 0
        var total = 0
        for v in range(n):
            if v != u and d[u * n + v] < n:
                count += 1
                total += d[u * n + v]
        ref r = scores[u]
        assert_equal(r.reachable, count)
        assert_equal(Int(r.distance_sum), total)
        var inverse = 1.0 / Float64(max(1, total))
        var local = Float64(count) * inverse
        var factor = Float64(count) / Float64(max(1, n - 1))
        var strict = inverse if count and count == n - 1 else Float64(0)
        assert_true(abs(r.reciprocal - strict) <= 2e-15)
        assert_true(abs(r.normalized - Float64(n - 1) * strict) <= 2e-15)
        assert_true(abs(r.local - local) <= 2e-15)
        assert_true(abs(r.adjusted - local * factor) <= 2e-15)
        assert_true(0 <= r.adjusted <= r.local <= 1)


def test_all_directed_and_undirected() raises:
    for code in range(4096):
        var arcs = List[Tuple[Int, Int]]()
        var bit = 0
        for u in range(4):
            arcs.append((u, u))
            for v in range(4):
                if u == v:
                    continue
                if code & (1 << bit):
                    arcs.append((u, v))
                    if (u + v) % 2:
                        arcs.append((u, v))
                bit += 1
        _check(4, arcs, closeness_centrality(CSRGraph(4, arcs)))
    for code in range(1024):
        var e = List[E]()
        var arcs = List[Tuple[Int, Int]]()
        var bit = 0
        for u in range(5):
            for v in range(u):
                if code & (1 << bit):
                    e.append(E(u, v))
                    arcs.append((u, v))
                    arcs.append((v, u))
                bit += 1
        _check(5, arcs, closeness_centrality(5, e))


def test_scaling_and_ownership() raises:
    _check(0, [], closeness_centrality(0, []))
    _check(1, [], closeness_centrality(CSRGraph(1, [])))
    var clique = List[E]()
    var star = List[E]()
    for u in range(1, 73):
        star.append(E(0, u))
        for v in range(u):
            clique.append(E(u, v))
    var c = closeness_centrality(73, clique)
    var s = closeness_centrality(73, star)
    for u in range(73):
        assert_equal(c[u].normalized, 1)
        assert_equal(c[u].adjusted, 1)
        assert_equal(s[u].local, 1.0 if u == 0 else 72.0 / 143.0)
    var split = closeness_centrality(74, star)
    assert_equal(split[0].reciprocal, 0)
    assert_equal(split[0].normalized, 0)
    assert_equal(split[0].local, 1)
    assert_equal(split[0].adjusted, 72.0 / 73.0)
    assert_equal(split[73].adjusted, 0)
    var g = AdjacencyListGraph(4)
    g.add_edge(0, 1)
    g.add_edge(1, 2)
    g.add_edge(0, 1)
    var saved = closeness_centrality(g)
    g.add_edge(2, 3)
    _check(4, [(0, 1), (1, 2)], saved)
    _check(4, [(0, 1), (1, 2), (2, 3)], closeness_centrality(g))
    var many = closeness_centrality(65537, [E(0, 1), E(1, 0), E(1, 1)])
    assert_equal(many[1].adjusted, 1.0 / 65536.0)
    assert_equal(many[2].reachable, 0)


@fieldwise_init
struct _Bad(DirectedGraph):
    var n: Int
    var degree: Int
    var dest: Int

    def vertex_count(self) -> Int:
        return self.n

    def out_degree(self, v: Int) raises -> Int:
        return self.degree

    def neighbor_at(self, v: Int, i: Int) raises -> Int:
        return self.dest


def test_bad_inputs() raises:
    for x in [Int.min, -1, Int.max]:
        with assert_raises():
            _ = closeness_centrality(_Bad(x, 0, 0))
        with assert_raises():
            _ = closeness_centrality(_Bad(2, x, 0))
        with assert_raises():
            _ = closeness_centrality(_Bad(2, 1, x))
        with assert_raises():
            _ = closeness_centrality(x, [])
        with assert_raises():
            _ = closeness_centrality(2, [E(0, x)])
    with assert_raises():
        _ = closeness_centrality(2, [E(1, 2)])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
