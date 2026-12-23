from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import BipartiteEdge, bipartite_cover, hopcroft_karp


def _covers(m: Int, edges: List[BipartiteEdge], mask: Int) -> Bool:
    for e in edges:
        if not (mask & ((1 << e.left) | (1 << (m + e.right)))):
            return False
    return True


def _check(m: Int, n: Int, edges: List[BipartiteEdge]) raises:
    var best = m + n
    for mask in range(1 << (m + n)):
        if _covers(m, edges, mask):
            var count = 0
            for i in range(m + n):
                count += (mask >> i) & 1
            best = min(count, best)
    var a = hopcroft_karp(m, n, edges)
    var c = bipartite_cover(m, n, edges, a.pairs)
    assert_equal(a.cardinality, best)
    assert_equal(c.left, a.cover_left)
    assert_equal(c.right, a.cover_right)
    assert_equal(len(c.left) + len(c.right), best)
    var bits = 0
    for u in c.left:
        assert_true(0 <= u and u < m)
        bits |= 1 << u
    for v in c.right:
        assert_true(0 <= v and v < n)
        bits |= 1 << (m + v)
    assert_true(_covers(m, edges, bits))


def test_all_small_graphs_and_subsets() raises:
    for m in range(4):
        for n in range(5):
            for mask in range(1 << (m * n)):
                var g = List[BipartiteEdge]()
                for i in range(m * n):
                    if mask & (1 << i):
                        g.append(BipartiteEdge(i // n, i % n))
                        g.append(BipartiteEdge(i // n, i % n))
                _check(m, n, g)


def test_invalid_or_nonmaximum() raises:
    var g: List[BipartiteEdge] = [
        BipartiteEdge(0, 0),
        BipartiteEdge(0, 1),
        BipartiteEdge(1, 0),
    ]
    with assert_raises():
        _ = bipartite_cover(2, 2, g, [BipartiteEdge(0, 0)])
    with assert_raises():
        _ = bipartite_cover(2, 2, g, [BipartiteEdge(1, 1)])
    with assert_raises():
        _ = bipartite_cover(2, 2, g, [BipartiteEdge(0, 0), BipartiteEdge(0, 1)])
    with assert_raises():
        _ = bipartite_cover(2, 2, g, [BipartiteEdge(1, 0), BipartiteEdge(0, 0)])
    with assert_raises():
        _ = bipartite_cover(2, 2, g, [BipartiteEdge(-1, 1)])
    with assert_raises():
        _ = bipartite_cover(1, 2, g, [])
    with assert_raises():
        _ = bipartite_cover(Int.max, 1, [], [])
    with assert_raises():
        _ = bipartite_cover(1, -1, [], [])


def test_long_alternating_chain() raises:
    var g = List[BipartiteEdge]()
    var pairs = List[BipartiteEdge]()
    for i in range(32768):
        g.append(BipartiteEdge(i, i))
        g.append(BipartiteEdge(i + 1, i))
        pairs.append(BipartiteEdge(i, i))
    var c = bipartite_cover(32769, 32768, g, pairs)
    assert_equal(len(c.left), 0)
    assert_equal(len(c.right), 32768)
    g.append(BipartiteEdge(0, 32768))
    with assert_raises():
        _ = bipartite_cover(32769, 32769, g, pairs)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
