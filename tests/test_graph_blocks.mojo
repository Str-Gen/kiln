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


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
