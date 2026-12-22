from std.collections import Set
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import GridGraph, AdjacencyListGraph, breadth_first_search


def test_explicit_graph_and_every_source() raises:
    for rows in range(5):
        for cols in range(5):
            for flags in range(4):
                var wr = Bool(flags & 1)
                var wc = Bool(flags & 2)
                var g = GridGraph(rows, cols, wr, wc)
                var n = rows * cols
                assert_equal(g.vertex_count(), n)
                var expected = AdjacencyListGraph(n)
                for i in range(n):
                    var x = i // cols
                    var y = i % cols
                    var a, b = g.coordinates(i)
                    assert_equal(a, x)
                    assert_equal(b, y)
                    assert_equal(g.vertex(x, y), i)
                    var neighbors = Set[Int]()
                    for j in range(g.out_degree(i)):
                        var u = g.neighbor_at(i, j)
                        assert_false(u in neighbors)
                        assert_true(u != i)
                        neighbors.add(u)
                    for j in range(n):
                        var dx = abs(x - j // cols)
                        var dy = abs(y - j % cols)
                        if wr:
                            dx = min(dx, rows - dx)
                        if wc:
                            dy = min(dy, cols - dy)
                        if dx + dy == 1:
                            expected.add_edge(i, j)
                            assert_true(j in neighbors)
                    assert_equal(g.out_degree(i), expected.out_degree(i))
                for i in range(n):
                    assert_equal(
                        breadth_first_search(g, i).distances,
                        breadth_first_search(expected, i).distances,
                    )


def test_order_and_large_dimensions() raises:
    var g = GridGraph(3, 5, True, True)
    var expected: List[Int] = [10, 5, 4, 1]
    for i in range(4):
        assert_equal(g.neighbor_at(0, i), expected[i])
    var strip = GridGraph(1, 2, True, True)
    assert_equal(strip.out_degree(0), 1)
    assert_equal(strip.neighbor_at(0, 0), 1)
    var large = GridGraph(1000000000, 10000000, True, True)
    assert_equal(large.vertex_count(), 10000000000000000)
    assert_equal(large.neighbor_at(0, 0), large.vertex_count() - 10000000)
    assert_equal(GridGraph(Int.max, 0).vertex_count(), 0)


def test_invalid() raises:
    with assert_raises():
        _ = GridGraph(-1, 0)
    with assert_raises():
        _ = GridGraph(1, -1)
    with assert_raises():
        _ = GridGraph(Int.max, 2)
    var g = GridGraph(3, 4)
    for i in [Int.min, -1, 12, Int.max]:
        with assert_raises():
            _ = g.coordinates(i)
        with assert_raises():
            _ = g.out_degree(i)
        with assert_raises():
            _ = g.neighbor_at(i, 0)
        with assert_raises():
            _ = g.neighbor_at(0, i)
        with assert_raises():
            _ = g.vertex(0, i)
    with assert_raises():
        _ = g.neighbor_at(0, 2)
    with assert_raises():
        _ = GridGraph(0, 3).coordinates(0)
    with assert_raises():
        _ = GridGraph(2, 0).vertex(0, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
