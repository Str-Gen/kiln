from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import graph_blocks, UndirectedEdge, connected_components
from std.collections import Set


def _count(
    e: List[UndirectedEdge], skip: Int = -1, drop: Int = -1
) raises -> Int:
    var f = List[UndirectedEdge]()
    for i in range(len(e)):
        if i != skip and e[i].u != drop and e[i].v != drop:
            f.append(e[i].copy())
    var labels = connected_components(5, f)
    var s = Set[Int]()
    for x in labels:
        s.add(x)
    return len(s) - Int(drop >= 0)


def test_removal() raises:
    for mask in range(1024):
        var edges = List[UndirectedEdge]()
        var bit = 1
        for v in range(5):
            for u in range(v):
                if mask & bit:
                    edges.append(UndirectedEdge(u, v))
                bit *= 2
        var b = graph_blocks(5, edges)
        var k = _count(edges)
        for v in range(5):
            assert_equal(b.articulation[v], _count(edges, -1, v) > k)
        for i in range(len(edges)):
            assert_equal(b.bridge[i], _count(edges, i) > k)
    var r = graph_blocks(
        3,
        [
            UndirectedEdge(0, 1),
            UndirectedEdge(1, 0),
            UndirectedEdge(1, 2),
            UndirectedEdge(1, 1),
        ],
    )
    assert_equal(r.block[0], r.block[1])
    assert_false(r.bridge[0])
    assert_true(r.bridge[2])
    assert_false(r.bridge[3])
    assert_true(r.block[2] != r.block[3])
    assert_equal(len(graph_blocks(0, []).block), 0)
    with assert_raises():
        _ = graph_blocks(0, [UndirectedEdge(0, 0)])


def _flood(edges: List[UndirectedEdge], root: Int, removed: Int) -> Int:
    # Plain fixed point on four vertices, independent of DFS and low links.
    var reached = 1 << root
    for _ in range(3):
        for e in edges:
            if e.u != removed and e.v != removed:
                var pair = (1 << e.u) | (1 << e.v)
                if pair & reached:
                    reached |= pair
    return reached


def test_multigraph_partitions() raises:
    # Nonloop edges share a block iff their remaining endpoints stay
    # connected after every single vertex deletion (including common ends).
    var state = UInt64(2101)
    for code in range(729):
        var perm: List[Int] = [0, 1, 2, 3]
        for j in range(3, 0, -1):
            state = state * 6364136223846793005 + 1442695040888963407
            perm.swap_elements(j, Int((state >> 32) % UInt64(j + 1)))
        var edges = List[UndirectedEdge]()
        var x = code
        for v in range(4):
            for u in range(v):
                for _ in range(x % 3):
                    edges.append(UndirectedEdge(perm[u], perm[v]))
                x //= 3
            edges.append(UndirectedEdge(v, v))
        for j in range(len(edges) - 1, 0, -1):
            state = state * 6364136223846793005 + 1442695040888963407
            edges.swap_elements(j, Int((state >> 32) % UInt64(j + 1)))
        var b = graph_blocks(4, edges)
        var labels = Set[Int]()
        for i in range(len(edges)):
            labels.add(b.block[i])
            ref a = edges[i]
            var shared = False
            for j in range(len(edges)):
                if i == j:
                    continue
                ref d = edges[j]
                var same = a.u != a.v and d.u != d.v
                for drop in range(4):
                    var start = a.v if a.u == drop else a.u
                    var end = d.v if d.u == drop else d.u
                    if not (_flood(edges, start, drop) & (1 << end)):
                        same = False
                assert_equal(b.block[i] == b.block[j], same)
                shared = shared or same
            assert_equal(b.bridge[i], a.u != a.v and not shared)
        for label in range(len(labels)):
            assert_true(label in labels)
        for drop in range(4):
            var cut = False
            for u in range(4):
                if u != drop:
                    var full = _flood(edges, u, -1) & ~(1 << drop)
                    if full != _flood(edges, u, drop):
                        cut = True
            assert_equal(b.articulation[drop], cut)


def test_deep_path() raises:
    var n = 50001
    var e = List[UndirectedEdge]()
    for i in range(n - 1):
        e.append(UndirectedEdge(i + 1, i))
    var b = graph_blocks(n, e)
    var labels = Set[Int]()
    for i in range(n - 1):
        assert_true(b.bridge[i])
        assert_equal(b.articulation[i], i != 0)
        labels.add(b.block[i])
    assert_false(b.articulation[n - 1])
    assert_equal(len(labels), n - 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
