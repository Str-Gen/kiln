"""Compare emitted blocks with a flat insertion log and small golden graphs."""
from std.testing import TestSuite, assert_equal, assert_raises
from std.memory import ArcPointer
from datastructures import (
    AdjacencyListGraph,
    DirectedGraph,
    SimpleUndirectedGraph,
    UndirectedEdge,
    write_graphviz_edges,
    write_graphviz,
)


def test_empty_and_mixed_graphs() raises:
    var out = String("prefix|")
    write_graphviz(out, AdjacencyListGraph())
    write_graphviz(out, SimpleUndirectedGraph(0, []))
    assert_equal(out, "prefix|digraph G {\n}\ngraph G {\n}\n")
    var edges: List[UndirectedEdge] = [
        UndirectedEdge(3, 0),
        UndirectedEdge(2, 0),
        UndirectedEdge(0, 3),
        UndirectedEdge(3, 2),
    ]
    var g = SimpleUndirectedGraph(4, edges)
    out = ""
    write_graphviz(out, g)
    assert_equal(out, "graph G {\n0;\n1;\n2;\n3;\n0--3 ;\n0--2 ;\n2--3 ;\n}\n")


def test_all_directed_graphs_of_order_three() raises:
    for mask in range(512):
        var g = AdjacencyListGraph(3)
        var log = List[Tuple[Int, Int]]()
        for i in range(9):
            var bit = (i * 5 + 2) % 9
            if (mask >> bit) & 1:
                for _ in range(1 + bit % 2):
                    g.add_edge(bit // 3, bit % 3)
                    log.append((bit // 3, bit % 3))
        var block = String()
        for u in range(3):
            for e in log:
                if e[0] == u:
                    block.write(u, "->", e[1], " ;\n")
        var out = String()
        write_graphviz_edges(out, g)
        assert_equal(out, block)
        var expected = String("digraph G {\n0;\n1;\n2;\n", block, "}\n")
        out = ""
        write_graphviz(out, g)
        assert_equal(out, expected)
        out = ""
        write_graphviz(out, g.to_csr())
        assert_equal(out, expected)


def test_all_simple_graphs_of_order_five() raises:
    for mask in range(1024):
        var edges = List[UndirectedEdge]()
        var expected = String()
        var i = 0
        for u in range(5):
            for v in range(u + 1, 5):
                if (mask >> i) & 1:
                    edges.append(UndirectedEdge(v, u))
                    edges.append(UndirectedEdge(u, v))
                    expected.write(u, "--", v, " ;\n")
                i += 1
        var out = String()
        write_graphviz_edges(out, SimpleUndirectedGraph(5, edges))
        assert_equal(out, expected)


@fieldwise_init
struct Partial(DirectedGraph, Movable):
    var calls: ArcPointer[List[Int]]

    def vertex_count(self) -> Int:
        return 3

    def out_degree(self, vertex: Int) raises -> Int:
        self.calls[].append(-1 - vertex)
        return 2

    def neighbor_at(self, vertex: Int, index: Int) raises -> Int:
        self.calls[].append(2 * vertex + index)
        if vertex == 1 and index == 0:
            raise Error("missing page")
        return index


def test_query_failure_keeps_prefix() raises:
    var calls = ArcPointer(List[Int]())
    var out = String()
    with assert_raises(contains="missing page"):
        write_graphviz(out, Partial(calls))
    assert_equal(out, "digraph G {\n0;\n1;\n2;\n0->0 ;\n0->1 ;\n")
    var trace: List[Int] = [-1, 0, 1, -2, 2]
    assert_equal(calls[], trace)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
