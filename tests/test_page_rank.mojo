from std.math import inf, nan, isfinite, nextafter
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import (
    AdjacencyListGraph,
    CSRGraph,
    DirectedGraph,
    page_rank,
)


def _check(g: AdjacencyListGraph, d: Float64, k: Int) raises:
    # Form the entire row-stochastic matrix with the constant term
    # inside each row. Multiply as a row vector, without renormalizing.
    var n = g.vertex_count()
    var matrix = List[Float64](length=n * n, fill=0)
    var scale = 1.0 / Float64(n)
    for u in range(n):
        var degree = g.out_degree(u)
        for v in range(n):
            var count = 0
            for w in g.neighbors(u):
                count += Int(w == v)
            matrix[u * n + v] = scale if degree == 0 else (
                1 - d
            ) * scale + d * Float64(count) / Float64(degree)
    var prev = List[Float64](length=n, fill=scale)
    var delta = Float64(0)
    for _ in range(k):
        var curr = List[Float64](length=n, fill=0)
        delta = 0
        for v in range(n):
            for u in range(n - 1, -1, -1):
                curr[v] += prev[u] * matrix[u * n + v]
            delta += abs(curr[v] - prev[v])
        prev = curr^
    var actual = page_rank(g, max_iterations=k, damping=d)
    var copy = page_rank(g.to_csr(), max_iterations=k, damping=d)
    assert_equal(actual.ranks, copy.ranks)
    assert_equal(actual.iterations, k)
    assert_equal(len(actual.ranks), n)
    assert_true(abs(actual.delta - delta) < 2.0e-13)
    assert_equal(actual.converged, k > 0 and actual.delta <= 1.0e-12)
    var mass = Float64(0)
    var dangling = Float64(0)
    for v in range(n):
        assert_true(0 <= actual.ranks[v] <= 1)
        assert_true(abs(prev[v] - actual.ranks[v]) < 5.0e-14)
        mass += actual.ranks[v]
        if g.out_degree(v) == 0:
            dangling += prev[v]
    assert_true(abs(mass - 1) < 2.0e-15)
    assert_true(abs(actual.dangling_mass - dangling) < 1.5e-13)


def test_all_three_vertex_digraphs() raises:
    for code in range(512):
        var g = AdjacencyListGraph(3)
        for i in range(9):
            if code & (1 << i):
                g.add_edge(i // 3, i % 3)
                if i % 2 == 0:
                    g.add_edge(i // 3, i % 3)
        var damping: List[Float64] = [0.0, 0.5, 0.85, 0.99999, 1.0]
        for d in damping:
            for k in [0, 1, 7, 23]:
                _check(g, d, k)


def test_stationary_and_limit_status() raises:
    var g = CSRGraph(3, [(0, 1), (1, 0), (2, 0)])
    var oscillation = page_rank(
        g, max_iterations=100, damping=1.0, early_stop=True
    )
    assert_equal(oscillation.iterations, 100)
    assert_false(oscillation.converged)
    assert_true(oscillation.delta > 0.6)
    var stopped = page_rank(
        g, max_iterations=1000, damping=0.5, early_stop=True
    )
    assert_true(stopped.converged)
    assert_true(0 < stopped.iterations < 1000)
    assert_true(stopped.delta <= 1.0e-12)
    var before = page_rank(
        g, max_iterations=stopped.iterations - 1, damping=0.5
    )
    assert_false(before.converged)
    var fixed = page_rank(g, max_iterations=stopped.iterations, damping=0.5)
    assert_equal(fixed.ranks, stopped.ranks)
    var copy = stopped.copy()
    stopped.ranks.clear()
    assert_equal(copy.ranks, fixed.ranks)
    var exact = page_rank(g, max_iterations=13, damping=0.0, tolerance=0.0)
    assert_equal(exact.iterations, 13)
    assert_true(exact.converged)
    assert_equal(exact.delta, Float64(0))
    var loose = page_rank(
        g,
        max_iterations=100,
        damping=1.0,
        tolerance=oscillation.delta,
        early_stop=True,
    )
    assert_equal(loose.iterations, 1)


def test_mass_and_isolates() raises:
    var empty = page_rank(CSRGraph(0, []))
    assert_true(empty.converged)
    assert_equal(len(empty.ranks), 0)
    assert_equal(empty.iterations, 0)
    assert_equal(empty.dangling_mass, 0)
    var single = page_rank(CSRGraph(1, []), early_stop=True)
    assert_equal(single.iterations, 1)
    assert_equal(single.dangling_mass, Float64(1))
    var n = 16384
    var g = AdjacencyListGraph(n)
    var all = page_rank(g, early_stop=True, tolerance=0.0)
    assert_equal(all.iterations, 1)
    assert_equal(all.dangling_mass, Float64(1))
    for i in range(n):
        g.add_edge(i, 0)
    var hub = page_rank(
        g, max_iterations=100, early_stop=True, damping=0.75, tolerance=0.0
    )
    assert_equal(hub.iterations, 2)
    assert_equal(hub.ranks[0], 0.75 + 0.25 / Float64(n))
    assert_equal(hub.dangling_mass, Float64(0))
    for i in range(1, n):
        assert_equal(hub.ranks[i], 0.25 / Float64(n))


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


def test_rejects_bad_inputs_before_zero_steps() raises:
    var g = CSRGraph(0, [])
    with assert_raises():
        _ = page_rank(g, max_iterations=-1)
    with assert_raises():
        _ = page_rank(g, damping=nextafter(Float64(1), Float64(2)))
    var bad: List[Float64] = [
        -1.0,
        nan[.float64](),
        inf[.float64](),
        -inf[.float64](),
    ]
    for x in bad:
        with assert_raises():
            _ = page_rank(g, damping=x)
        with assert_raises():
            _ = page_rank(g, tolerance=x)
    for v in [Int.min, -1, Int.max]:
        with assert_raises():
            _ = page_rank(_Bad(v, 0, 0), max_iterations=0)
        with assert_raises():
            _ = page_rank(_Bad(2, v, 0), max_iterations=0)
        with assert_raises():
            _ = page_rank(_Bad(2, 1, v), max_iterations=0)


def test_nearly_undamped_sink_and_threshold() raises:
    var g = AdjacencyListGraph(13)
    for u in range(12):
        for i in range(1 + u):
            g.add_edge(u, (u * i + 3) % 13)
    _check(g, nextafter(Float64(1), Float64(0)), 31)
    var first = page_rank(g, max_iterations=1)
    assert_true(first.delta > 0)
    var below = nextafter(first.delta, Float64(0))
    assert_false(page_rank(g, max_iterations=1, tolerance=below).converged)
    assert_true(page_rank(g, max_iterations=1, tolerance=first.delta).converged)
    var initial = page_rank(g, max_iterations=0, early_stop=True)
    assert_false(initial.converged)
    assert_equal(initial.dangling_mass, 1.0 / Float64(13))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
