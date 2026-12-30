"""Every ordered subset, omitted source rows and independent copies."""

from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import CSRGraph, DirectedGraph, induced_graph
from graph_copy_model import arcs_for, check_copy


def test_selections() raises:
    for mask in range(512):
        var arcs = arcs_for(mask)
        var g = CSRGraph(3, arcs)
        check_copy(induced_graph(g, List[Int]()), 3, arcs, [])
        for a in range(3):
            check_copy(induced_graph(g, [a]), 3, arcs, [a])
            for b in range(3):
                if a == b:
                    continue
                check_copy(induced_graph(g, [a, b]), 3, arcs, [a, b])
                var all_ids: List[Int] = [a, b, 3 - a - b]
                check_copy(induced_graph(g, all_ids), 3, arcs, all_ids)


@fieldwise_init
struct SparseSelection(DirectedGraph):
    def vertex_count(self) -> Int:
        return 4

    def out_degree(self, vertex: Int) raises -> Int:
        if vertex == 1:
            return 50000000
        return 2

    def neighbor_at(self, vertex: Int, index: Int) raises -> Int:
        if vertex != 2:
            raise Error("unselected source read")
        return index + 1


def test_omitted_rows() raises:
    var result = induced_graph(SparseSelection(), [2])
    assert_equal(result.original_edge_count(), 50000006)
    assert_equal(result.graph().edge_count(), 1)
    assert_equal(result.graph().neighbor_at(0, 0), 0)
    assert_equal(result.original_position(0, 0), 50000003)
    var empty = induced_graph(SparseSelection(), List[Int]())
    assert_equal(empty.original_edge_count(), 50000006)
    assert_equal(empty.graph().vertex_count(), 0)
    with assert_raises(contains="unselected source read"):
        _ = induced_graph(SparseSelection(), [2, 0])


def test_nested_and_invalid() raises:
    var g = CSRGraph(5, [(0, 0), (2, 0), (2, 1), (2, 0), (1, 2)])
    var order: List[Int] = [4, 2, 0, 3]
    var first = induced_graph(g, order)
    order.clear()
    var second = induced_graph(first.graph(), [2, 1])
    check_copy(second, 4, [(1, 2), (1, 2), (2, 2)], [2, 1])
    assert_equal(first.positions()[second.positions()[2]], 4)
    for bad in [[0, 0], [1, -1], [1, 5], [Int.max, 0]]:
        with assert_raises():
            _ = induced_graph(g, bad)
    with assert_raises():
        _ = induced_graph(g, [0, 1, 2, 3, 4, 0])
    var none = CSRGraph(0, [])
    check_copy(induced_graph(none, List[Int]()), 0, [], [])
    with assert_raises():
        _ = induced_graph(none, [0])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
