"""Test all relabelings of every small directed graph with a duplicate."""

from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    AdjacencyListGraph,
    CSRGraph,
    DirectedGraph,
    GraphCopy,
    relabel_graph,
)
from graph_copy_model import arcs_for, check_copy


def test_permutations() raises:
    for mask in range(512):
        var arcs = arcs_for(mask)
        var g = CSRGraph(3, arcs)
        var rows = AdjacencyListGraph(3)
        for arc in arcs:
            rows.add_edge(arc[0], arc[1])
        for a in range(3):
            for b in range(3):
                if a == b:
                    continue
                var labels = [a, b, 3 - a - b]
                var order: List[Int] = [0, 1, 2]
                for i in range(3):
                    order[labels[i]] = i
                check_copy(relabel_graph(g, labels), 3, arcs, order)
                check_copy(relabel_graph(rows, labels), 3, arcs, order)


def test_empty_and_independence() raises:
    check_copy(GraphCopy(), 0, [], [])
    check_copy(relabel_graph(CSRGraph(0, []), List[Int]()), 0, [], [])
    var g = AdjacencyListGraph(4)
    g.add_edge(3, 1)
    var labels = [1, 2, 0, 3]
    var result = relabel_graph(g, labels)
    g.add_edge(0, 0)
    labels[3] = 0
    var clone = result.copy()
    result = GraphCopy()
    check_copy(clone, 4, [(3, 1)], [2, 0, 1, 3])
    check_copy(result, 0, [], [])
    for arg in [(-1, 0), (4, 0), (0, 0), (3, -1), (3, 1)]:
        with assert_raises():
            _ = clone.original_position(arg[0], arg[1])


@fieldwise_init
struct Invalid(DirectedGraph):
    var n: Int
    var degree: Int
    var destination: Int

    def vertex_count(self) -> Int:
        return self.n

    def out_degree(self, vertex: Int) raises -> Int:
        return self.degree

    def neighbor_at(self, vertex: Int, index: Int) raises -> Int:
        return self.destination


def test_rejections() raises:
    var g = CSRGraph(3, [(2, 0)])
    var invalid: List[List[Int]] = [
        [1, 2],
        [0, 1, 2, 3],
        [0, 0, 2],
        [-1, 0, 1],
        [1, 2, 3],
    ]
    for labels in invalid:
        with assert_raises():
            _ = relabel_graph(g, labels)
    assert_equal(g.edge_count(), 1)
    for n in [-1, Int.max]:
        with assert_raises():
            _ = relabel_graph(Invalid(n, 0, 0), List[Int]())
        with assert_raises():
            _ = relabel_graph(Invalid(1, n, 0), [0])
        with assert_raises():
            _ = relabel_graph(Invalid(1, 1, n), [0])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
