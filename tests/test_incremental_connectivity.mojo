from std.collections import Counter
from std.sys import size_of
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    DisjointSet,
    UndirectedEdge,
    connect_edges,
    connected_components,
)

comptime Edge = UndirectedEdge


def _check(mut s: DisjointSet, arcs: List[Edge]) raises:
    var labels = connected_components(len(s), arcs)
    var freq = Counter[Int]()
    for x in labels:
        freq[x] += 1
    assert_equal(s.component_count(), len(freq))
    for u in range(len(s)):
        assert_equal(s.size(u), freq[labels[u]])
        assert_equal(labels[s.leader(u)], labels[u])
        for v in range(len(s)):
            assert_equal(s.same(u, v), labels[u] == labels[v])


def test_every_prefix_and_chunk_boundary() raises:
    var choices: List[Edge] = [
        Edge(0, 0),
        Edge(0, 1),
        Edge(0, 2),
        Edge(1, 1),
        Edge(1, 2),
        Edge(2, 2),
    ]
    for code in range(1296):
        var rest = code
        var live = DisjointSet(4)
        var arcs = List[Edge]()
        for i in range(4):
            var e = choices[rest % 6].copy()
            rest //= 6
            if i % 2:
                e = Edge(e.v, e.u)
            arcs.append(e.copy())
            _ = live.merge(e.u, e.v)
            _check(live, arcs)
        for split in range(5):
            var chunks = DisjointSet(4)
            var k = connect_edges(chunks, arcs[:split])
            assert_equal(k, 4 - chunks.component_count())
            k += connect_edges(chunks, arcs[split:])
            assert_equal(k, 4 - live.component_count())
            _check(chunks, arcs)


def test_larger_network_rebuild() raises:
    var s = UInt64(2901)
    var arcs = List[Edge]()
    var live = DisjointSet(43)
    for i in range(257):
        s = s * 6364136223846793005 + 1442695040888963407
        var x = Int(s >> 32)
        arcs.append(Edge(x % 41, (x >> 9) % 41))
        var previous = live.component_count()
        var joined = connect_edges(live, arcs[i : i + 1])
        assert_equal(joined, previous - live.component_count())
        _check(live, arcs)
    var independent = live.copy()
    _ = independent.merge(41, 42)
    assert_equal(live.size(41), 1)
    assert_equal(independent.size(41), 2)


def test_atomic_preflight() raises:
    var empty = DisjointSet(0)
    var none = List[Edge]()
    assert_equal(connect_edges(empty, none[:]), 0)
    var live = DisjointSet(6)
    for a in [(0, 1), (2, 3), (0, 2)]:
        _ = live.merge(a[0], a[1])
    var parent = live._parent_or_size.copy()
    for bad in [Int.min, -1, 6, Int.max]:
        for e in [Edge(0, bad), Edge(bad, 0)]:
            var chunk: List[Edge] = [Edge(3, 4), Edge(4, 5), e.copy()]
            with assert_raises():
                _ = connect_edges(live, chunk[:])
            assert_equal(live._parent_or_size, parent)
            assert_equal(live.component_count(), 3)
    for n in [Int.max, Int.max // size_of[Int]() + 1, Int.min]:
        with assert_raises():
            _ = DisjointSet(n)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
