"""Check FIFO discovery independently, including arcs outside the BFS tree."""

from std.collections import Deque
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    AdjacencyListGraph,
    CSRGraph,
    DirectedGraph,
    breadth_first_search,
    reachable_graph,
)
from graph_copy_model import arcs_for, check_copy


def _order(arcs: List[Tuple[Int, Int]], source: Int) raises -> List[Int]:
    var todo = Deque[Int]()
    var order: List[Int] = [source]
    todo.append(source)
    while todo:
        var u = todo.popleft()
        for edge in arcs:
            if edge[0] == u and edge[1] not in order:
                order.append(edge[1])
                todo.append(edge[1])
    return order^


def test_small_graphs() raises:
    for mask in range(512):
        var arcs = arcs_for(mask)
        var g = CSRGraph(4, arcs)
        for u in range(4):
            var expected = _order(arcs, u)
            var copied = reachable_graph(g, u)
            check_copy(copied, 4, arcs, expected)
            assert_equal(breadth_first_search(g, u).order, expected)


def test_branching_and_cycles() raises:
    var arcs: List[Tuple[Int, Int]] = [
        (2, 4),
        (0, 2),
        (4, 6),
        (0, 2),
        (4, 5),
        (0, 1),
        (1, 6),
        (6, 3),
        (5, 6),
        (4, 4),
        (3, 6),
        (7, 0),
    ]
    var g = AdjacencyListGraph(9)
    for arc in arcs:
        g.add_edge(arc[0], arc[1])
    check_copy(reachable_graph(g, 0), 9, arcs, [0, 2, 1, 4, 6, 5, 3])
    for u in range(9):
        check_copy(reachable_graph(g, u), 9, arcs, _order(arcs, u))
    for u in [-1, 9, Int.max]:
        with assert_raises():
            _ = reachable_graph(g, u)
    with assert_raises():
        _ = reachable_graph(CSRGraph(0, []), 0)


@fieldwise_init
struct Chain(DirectedGraph):
    var n: Int

    def vertex_count(self) -> Int:
        return self.n

    def out_degree(self, vertex: Int) raises -> Int:
        return 1

    def neighbor_at(self, vertex: Int, index: Int) raises -> Int:
        if vertex == 0:
            raise Error("unreachable row")
        return max(1, vertex - 1)


def test_deep_and_unreachable() raises:
    var n = 50001
    var g = Chain(n)
    var result = reachable_graph(g, n - 1)
    assert_equal(result.graph().vertex_count(), n - 1)
    assert_equal(result.graph().edge_count(), n - 1)
    assert_equal(result.labels()[0], -1)
    for i in range(n - 1):
        if result.original_position(
            i, 0
        ) != n - 1 - i or result.graph().neighbor_at(i, 0) != min(i + 1, n - 2):
            raise Error("invalid path at ", i)
    with assert_raises(contains="unreachable row"):
        _ = reachable_graph(g, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
