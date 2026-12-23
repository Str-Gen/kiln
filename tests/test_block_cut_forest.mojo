from std.collections import Set
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import BlockCutForest, UndirectedEdge

comptime E = UndirectedEdge


def _closure(n: Int, edges: List[E], removed: Int) -> List[Int]:
    var reachable = List[Int](length=n, fill=0)
    for u in range(n):
        if u != removed:
            reachable[u] = 1 << u
    for e in edges:
        if e.u != removed and e.v != removed:
            reachable[e.u] |= 1 << e.v
            reachable[e.v] |= 1 << e.u
    for k in range(n):
        for u in range(n):
            if reachable[u] & (1 << k):
                reachable[u] |= reachable[k]
    return reachable^


def _check(n: Int, edges: List[E]) raises:
    var g = BlockCutForest(n, edges)
    assert_equal(g.vertex_count(), n)
    assert_equal(len(g.forest()), n + g.block_count())
    var links = Set[Tuple[Int, Int]]()
    for i in range(len(edges)):
        var node = g.block_node(i)
        assert_true(n <= node < len(g.forest()))
        links.add((edges[i].u, node))
        links.add((edges[i].v, node))
    var count = 0
    for i in range(len(g.forest())):
        var p = g.forest().parent(i)
        if p >= 0:
            assert_true((min(i, p), max(i, p)) in links)
            count += 1
        else:
            assert_true(i < n)
    assert_equal(count, len(links))
    var before = _closure(n, edges, -1)
    for x in range(n):
        var after = _closure(n, edges, x)
        var cut = False
        for a in range(n):
            var least = 0
            while not (before[a] & (1 << least)):
                least += 1
            assert_equal(g.forest().root(a), least)
            for b in range(n):
                var was = Bool(before[a] & (1 << b))
                var now = Bool(after[a] & (1 << b))
                var lost = was and not now and x != a and x != b
                assert_equal(g.connected_after_removal(a, b, x), now)
                assert_equal(g.separates(a, b, x), lost)
                cut = cut or lost
        assert_equal(g.is_articulation(x), cut)


def test_every_triple_multigraphs() raises:
    _check(0, [])
    for code in range(729):
        for loops in range(16):
            var edges = List[E]()
            var rest = code
            for v in range(4):
                if loops & (1 << v):
                    edges.append(E(v, v))
                for u in range(v):
                    if rest % 3:
                        edges.append(E(v, u))
                    if rest % 3 == 2:
                        edges.append(E(u, v))
                    rest //= 3
            _check(4, edges)


def test_all_simple_five_vertices() raises:
    for mask in range(1024):
        var edges = List[E]()
        var bit = 0
        for v in range(5):
            for u in range(v):
                if mask & (1 << bit):
                    edges.append(E(u, v))
                bit += 1
        _check(5, edges)


def test_long_path_large_fanout_and_copy() raises:
    var n = 32769
    var edges = List[E]()
    for i in range(1, n):
        edges.append(E(i - 1, i))
    var path = BlockCutForest(n, edges)
    edges.clear()
    for i in range(1, n):
        edges.append(E(0, i))
    var star = BlockCutForest(n, edges)
    edges.clear()
    assert_equal(path.block_count(), n - 1)
    assert_equal(path.forest().depth(n - 1), 2 * (n - 1))
    for i in range(1, n - 1):
        assert_true(path.separates(0, n - 1, i))
        assert_true(star.separates(i, i + 1, 0))
        assert_false(star.separates(i, i + 1, n - 1))
    var copy = path.copy()
    path = BlockCutForest(0, [])
    assert_equal(path.vertex_count(), 0)
    assert_true(copy.separates(0, 4, 2))


def test_endpoint_failures_and_loops() raises:
    var g = BlockCutForest(3, [E(1, 1), E(1, 1), E(1, 0)])
    assert_false(g.is_articulation(1))
    assert_true(g.block_node(0) != g.block_node(1))
    assert_false(g.separates(0, 2, 1))
    for i in [Int.min, -1, 3, Int.max]:
        with assert_raises():
            _ = g.block_node(i)
        with assert_raises():
            _ = g.separates(0, 0, i)
        with assert_raises():
            _ = g.connected_after_removal(i, 1, 1)
        with assert_raises():
            _ = g.connected_after_removal(0, i, 0)
        with assert_raises():
            _ = g.is_articulation(i)
        with assert_raises():
            _ = BlockCutForest(3, [E(0, i)])
    with assert_raises():
        _ = BlockCutForest(Int.max, [])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
