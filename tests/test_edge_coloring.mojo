from std.collections import Set
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import SimpleUndirectedGraph, UndirectedEdge, edge_coloring
from datastructures.edge_coloring import _State


def check(g: SimpleUndirectedGraph) raises:
    var n = g.vertex_count()
    var c = edge_coloring(g)
    assert_equal(len(c.edges), g.edge_count())
    assert_equal(len(c.colors), g.edge_count())
    var peak = 0
    var i = 0
    var bound = 0
    var used = List[Bool](length=n * n, fill=False)
    for u in range(n):
        peak = max(peak, g.degree(u))
        for v in g.neighbors(u):
            if v <= u:
                continue
            assert_equal(c.edges[i].u, u)
            assert_equal(c.edges[i].v, v)
            var k = c.colors[i]
            assert_true(0 <= k and k < c.color_count and k < n)
            assert_true(not used[u * n + k] and not used[v * n + k])
            used[u * n + k] = True
            used[v * n + k] = True
            bound = max(bound, k + 1)
            i += 1
    assert_equal(bound, c.color_count)
    assert_true(peak <= bound and bound <= peak + 1)


def test_all_small_graphs() raises:
    for n in range(7):
        for bits in range(1 << (n * (n - 1) // 2)):
            var pairs = List[UndirectedEdge]()
            var i = 0
            for u in range(n):
                for v in range(u + 1, n):
                    if bits & (1 << i):
                        pairs.append(UndirectedEdge(v, u))
                    i += 1
            check(SimpleUndirectedGraph(n, pairs))


def test_permuted_dense_sparse_and_odd() raises:
    for n in [7, 11, 16, 29, 53, 64, 127]:
        for rate in [1, 9, 38, 91, 100]:
            var pairs = List[UndirectedEdge]()
            for v in range(n - 1, -1, -1):
                for u in range(v):
                    if ((u * 13 + v * 37) ^ ((u + v) * 97)) % 100 < rate:
                        pairs.append(UndirectedEdge(u, v))
                        if (u + v) % 13 == 0:
                            pairs.append(UndirectedEdge(v, u))
            var g = SimpleUndirectedGraph(n, pairs)
            check(g)
            if rate == 100 and n % 2 == 1:
                assert_equal(edge_coloring(g).color_count, n)


def test_isolates_and_star() raises:
    var pairs = List[UndirectedEdge]()
    for u in range(1, 1025):
        pairs.append(UndirectedEdge(0, u))
    var g = SimpleUndirectedGraph(16384, pairs)
    var result = edge_coloring(g)
    var used = Set[Int]()
    for c in result.colors:
        used.add(c)
    assert_equal(len(used), 1024)
    assert_equal(result.color_count, 1024)


def test_random_and_circulant_graphs() raises:
    var state = UInt64(3)
    for n in [8, 21, 60, 96, 200]:
        for degree in [2, 7, n // 4, n // 2 - 1]:
            var ring = List[UndirectedEdge]()
            var mixed = List[UndirectedEdge]()
            for u in range(n):
                for j in range(1, degree // 2 + 1):
                    ring.append(UndirectedEdge(u, (u + j) % n))
                    state = state * 6364136223846793005 + 1442695040888963407
                    var v = Int((state >> 33) % UInt64(n))
                    if v != u:
                        mixed.append(UndirectedEdge(u, v))
            check(SimpleUndirectedGraph(n, ring))
            check(SimpleUndirectedGraph(n, mixed))


def test_scanned_and_indexed_paths_agree() raises:
    # Short alternating paths scan rows and long ones index two classes.
    var n = 24
    var pairs = List[UndirectedEdge]()
    for u in range(n):
        for v in range(u + 1, n):
            if (u * 5 + v * 11) % 7:
                pairs.append(UndirectedEdge(u, v))
    var g = SimpleUndirectedGraph(n, pairs)
    var coloring = edge_coloring(g)
    var state = _State(n, coloring.edges.copy(), coloring.color_count)
    for i in range(len(coloring.edges)):
        state._paint(i, coloring.colors[i])
    var compared = 0
    for v in range(n):
        for c in range(coloring.color_count):
            var present = False
            for i in state._rows[v]:
                present = present or state._colors[i] == c
            if present:
                continue
            for d in range(coloring.color_count):
                if c == d:
                    continue
                var scanned = state._path(v, c, d, Int.max)
                assert_equal(state._indexed_path(v, c, d), scanned)
                if len(scanned):
                    assert_equal(len(state._path(v, c, d, 0)), 0)
                    compared += 1
    assert_true(compared > 100)
    for side in range(2):
        for i in state._index[side]:
            assert_equal(i, -1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
