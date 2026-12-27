from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    SimpleUndirectedGraph,
    UndirectedEdge,
    graph_wavefront,
    sloan_ordering,
)


def test_explicit_components() raises:
    var g = SimpleUndirectedGraph(
        5, [UndirectedEdge(1, 4), UndirectedEdge(4, 0)]
    )
    var seed: List[Tuple[Int, Int]] = [(3, 3), (1, 0), (2, 2)]
    var result = sloan_ordering(g, seed)
    assert_equal(result.order, [3, 1, 4, 0, 2])
    for i in range(5):
        assert_equal(result.inverse[result.order[i]], i)
    assert_equal(graph_wavefront(g, result.order).counts, [1, 2, 2, 1, 1])
    for bad in [(-1, 3), (5, 3), (3, -1), (3, 5), (3, 4), (1, 3), (2, 2)]:
        seed[0] = bad
        with assert_raises():
            _ = sloan_ordering(g, seed)
    seed.clear()
    with assert_raises():
        _ = sloan_ordering(g, seed)
    assert_equal(len(sloan_ordering(SimpleUndirectedGraph(0, [])).order), 0)


def _check(g: SimpleUndirectedGraph, start: Int, end: Int) raises:
    # Recompute the front and priorities from scratch after each choice.
    # A neighbor contributes once when activated or chosen directly.
    var n = g.vertex_count()
    var distance = List[Int](length=n, fill=n)
    distance[end] = 0
    for _ in range(n):
        for u in range(n):
            for v in g.neighbors(u):
                distance[v] = min(distance[v], distance[u] + 1)
    for d in distance:
        if d == n:
            return
    var endpoints: List[Tuple[Int, Int]] = [(start, end)]
    var layout = sloan_ordering(g, endpoints)
    var front = graph_wavefront(g, layout.order)
    var done = List[Bool](length=n, fill=False)
    var active = List[Bool](length=n, fill=False)
    for i in range(n):
        var expected = start
        if i:
            var priority = Int.min
            for u in range(n):
                if done[u]:
                    continue
                var score = distance[u] - 2 * Int(not active[u])
                var eligible = active[u]
                for v in g.neighbors(u):
                    if not done[v] and not active[v]:
                        score -= 2
                    else:
                        eligible = True
                if eligible and score > priority:
                    priority = score
                    expected = u
        assert_equal(layout.order[i], expected)
        assert_equal(layout.inverse[expected], i)
        done[expected] = True
        var width = 1
        for u in range(n):
            active[u] = False
            if not done[u]:
                for v in g.neighbors(u):
                    if done[v]:
                        active[u] = True
                        width += 1
                        break
        assert_equal(front.counts[i], width)


def test_scan_model() raises:
    for n in range(1, 6):
        for bits in range(1 << (n * (n - 1) // 2)):
            var edges = List[UndirectedEdge]()
            var i = 0
            for u in range(n):
                for v in range(u + 1, n):
                    if bits & (1 << i):
                        edges.append(UndirectedEdge(v, u))
                    i += 1
            var g = SimpleUndirectedGraph(n, edges)
            _check(g, 0, n - 1)
            _check(g, bits % n, (bits // 3) % n)


def test_automatic_components_and_wide_rows() raises:
    for n in [0, 1, 7, 8, 13, 16, 17, 31, 34, 73, 203]:
        var edges = List[UndirectedEdge]()
        for i in range(1, n):
            if i % 7:
                edges.append(UndirectedEdge(0, i))
            if i > 7:
                edges.append(UndirectedEdge(i - 7, i))
        var g = SimpleUndirectedGraph(n, edges)
        var scalar = sloan_ordering(g)
        assert_equal(len(scalar.order), n)
        for i in range(n):
            assert_equal(scalar.inverse[scalar.order[i]], i)
        comptime for w in [2, 4, 8, 16]:
            var vector = sloan_ordering[w](g)
            assert_equal(vector.order, scalar.order)
            assert_equal(vector.inverse, scalar.inverse)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
