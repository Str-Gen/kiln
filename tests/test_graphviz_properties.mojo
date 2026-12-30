"""Check callback effects, staging, property IDs and invalid attributes."""
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    AdjacencyListGraph,
    SimpleUndirectedGraph,
    UndirectedEdge,
    GraphOutputEdge,
    GraphvizAttributes,
    GraphvizProperties,
    write_graphviz,
    EdgePropertyMap,
)


@fieldwise_init
struct Names(GraphvizProperties, Movable):
    var log: List[Int]
    var names: EdgePropertyMap[String]
    var stop: Int

    def graph(mut self, mut attrs: GraphvizAttributes) raises:
        self.log.append(-1)
        attrs.add("label", 'Stations "east"')
        if self.stop == -1:
            raise Error("stop")

    def node(mut self, vertex: Int, mut attrs: GraphvizAttributes) raises:
        self.log.append(vertex)
        if vertex == 0:
            attrs.add("label", "A\\N")
            attrs.add("color", "red")
        if vertex == self.stop:
            attrs.add("label", "discarded")
            raise Error("stop")

    def edge(
        mut self, e: GraphOutputEdge, mut attrs: GraphvizAttributes
    ) raises:
        self.log.append(100 + e.edge_id)
        self.log.append(10 * e.source + e.target)
        attrs.add("label", self.names.at(e.edge_id))
        if self.stop == 100 + e.edge_id:
            attrs.add("name", "a\0b")


def _names(stop: Int = 987) raises -> Names:
    return Names(
        [],
        EdgePropertyMap[String]([2, 0, 1], ["loop", "first", "next\nline"]),
        stop,
    )


def _graph() raises -> AdjacencyListGraph:
    var g = AdjacencyListGraph(3)
    g.add_edge(1, 1)
    g.add_edge(0, 2)
    g.add_edge(0, 2)
    return g^


def test_output_order() raises:
    var g = _graph()
    var p = _names()
    var out = String()
    write_graphviz(out, g.to_csr(), p)
    assert_equal(
        out,
        (
            'digraph G {\ngraph [label="Stations'
            ' \\"east\\""];\n0[label="A\\\\N", color="red"];\n1;\n2;\n0->2'
            ' [label="first"];\n0->2 [label="next\\nline"];\n1->1'
            ' [label="loop"];\n}\n'
        ),
    )
    var expected: List[Int] = [-1, 0, 1, 2, 100, 2, 101, 2, 102, 11]
    assert_equal(p.log, expected)
    out = ""
    var undirected = SimpleUndirectedGraph(
        3, [UndirectedEdge(2, 1), UndirectedEdge(1, 0)]
    )
    p = _names()
    write_graphviz(out, undirected, p)
    expected = [-1, 0, 1, 2, 100, 1, 101, 12]
    assert_equal(p.log, expected)
    assert_equal(
        out,
        (
            'graph G {\ngraph [label="Stations \\"east\\""];\n0[label="A\\\\N",'
            ' color="red"];\n1;\n2;\n0--1 [label="first"];\n1--2'
            ' [label="next\\nline"];\n}\n'
        ),
    )


def test_failed_statement() raises:
    var out = String()
    var g = _graph()
    var p = _names(-1)
    with assert_raises(contains="stop"):
        write_graphviz(out, g, p)
    assert_equal(out, "digraph G {\n")
    assert_equal(len(p.log), 1)
    p = _names(1)
    out = ""
    with assert_raises(contains="stop"):
        write_graphviz(out, g, p)
    assert_equal(
        out,
        (
            'digraph G {\ngraph [label="Stations'
            ' \\"east\\""];\n0[label="A\\\\N", color="red"];\n'
        ),
    )
    assert_equal(len(p.log), 3)
    p = _names(101)
    out = ""
    with assert_raises(contains="control"):
        write_graphviz(out, g, p)
    assert_equal(
        out,
        (
            'digraph G {\ngraph [label="Stations'
            ' \\"east\\""];\n0[label="A\\\\N", color="red"];\n1;\n2;\n0->2'
            ' [label="first"];\n'
        ),
    )
    assert_equal(len(p.log), 8)


@fieldwise_init
struct GraphOnly(GraphvizProperties):
    def graph(mut self, mut attrs: GraphvizAttributes) raises:
        attrs.add("NoDe", "")
        for name in ["", "2x", "a.", "a,b", "a]b", "é", "a=", "a\n"]:
            with assert_raises(contains="attribute name"):
                attrs.add(name, "bad")
        with assert_raises(contains="control"):
            attrs.add("_ok", "\r")
        attrs.add("_ok2", "first")
        attrs.add("_ok2", "second")


@fieldwise_init
struct Empty(GraphvizProperties):
    pass


def test_defaults_and_atomic_add() raises:
    var out = String()
    var props = GraphOnly()
    write_graphviz(out, AdjacencyListGraph(), props)
    assert_equal(
        out, 'digraph G {\ngraph ["NoDe"="", _ok2="first", _ok2="second"];\n}\n'
    )
    var expected = String()
    var g = _graph()
    write_graphviz(expected, g)
    out = ""
    var empty = Empty()
    write_graphviz(out, g, empty)
    assert_equal(out, expected)


def test_standalone_assignments() raises:
    var attrs = GraphvizAttributes()
    assert_equal(String(attrs), "")
    for name in ["sTrict", "Graph", "DIGRAPH", "NODE", "edGe", "subgraph"]:
        attrs.add(name, "A")
    assert_equal(
        String(attrs),
        (
            '["sTrict"="A", "Graph"="A", "DIGRAPH"="A", "NODE"="A", "edGe"="A",'
            ' "subgraph"="A"]'
        ),
    )
    var expected = String("[")
    attrs = GraphvizAttributes()
    for i in range(300):
        var key = String("color_", i)
        var value = String("É🙂", i)
        if i:
            expected.write(", ")
        expected.write(key, '="', value, '"')
        attrs.add(key, value)
        key = ""
        value = ""
        assert_equal(key, value)
    expected.write("]")
    assert_equal(String(attrs), expected)
    assert_equal(String(attrs), expected)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
