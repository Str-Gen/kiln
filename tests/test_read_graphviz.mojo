"""Round-trip the writer and independently model nested DOT statements."""

from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import (
    AdjacencyListGraph,
    DOTError,
    GraphvizAttributes,
    GraphvizProperties,
    GraphOutputEdge,
    read_graphviz,
    write_graphviz,
)


@fieldwise_init
struct Tags(GraphvizProperties, Movable):
    def graph(mut self, mut attrs: GraphvizAttributes) raises:
        attrs.add("graph", 'α "label"🌟')

    def node(mut self, vertex: Int, mut attrs: GraphvizAttributes) raises:
        attrs.add("Node", "v" + String(vertex))
        attrs.add("label", "one\ntwo\\end")

    def edge(
        mut self, edge: GraphOutputEdge, mut attrs: GraphvizAttributes
    ) raises:
        attrs.add("n", String(edge.edge_id))


def test_writer_round_trip() raises:
    for n in range(41):
        var graph = AdjacencyListGraph(n)
        for i in range(n):
            for j in range(i % 5):
                graph.add_edge(i, (j * j + i) % n)
        var s = String()
        var tags = Tags()
        write_graphviz(s, graph, tags)
        var doc = read_graphviz[16](s)
        assert_equal(doc.name.value(), String("G"))
        assert_equal(doc.attributes["graph"], String('α "label"🌟'))
        ref g = doc.topology
        assert_true(g.directed())
        assert_equal(g.node_count(), n)
        assert_equal(g.edge_count(), graph.edge_count())
        var edges = 0
        for i in range(n):
            assert_equal(g.node(i).name, String(i))
            assert_equal(g.node(i).attributes["Node"], "v" + String(i))
            assert_equal(
                g.node(i).attributes["label"], String("one\\ntwo\\\\end")
            )
            for j in range(graph.out_degree(i)):
                ref e = g.edge(edges)
                assert_equal(e.source, i)
                assert_equal(e.target, graph.neighbor_at(i, j))
                assert_equal(e.attributes["n"], String(edges))
                edges += 1


def _nested[w: Int]() raises:
    var doc = read_graphviz[w](
        'strict graph "graph" { graph [name=outer] title="one"+"two";'
        " node [x=base]; edge [y=red]; a; subgraph nested {"
        ' graph [name=local]; node [x=inner]; edge [y=blue]; a--b--"node";'
        ' { node [x=leaf] c } d } b--a [z=7] b--b; e; "a"[k=v] }'
    )
    ref g = doc.topology
    assert_true(g.strict())
    assert_false(g.directed())
    assert_equal(doc.name.value(), String("graph"))
    assert_equal(doc.attributes["name"], String("outer"))
    assert_equal(doc.attributes["title"], String("onetwo"))
    var names: List[String] = ["a", "b", "node", "c", "d", "e"]
    var colors: List[String] = [
        "base",
        "inner",
        "inner",
        "leaf",
        "inner",
        "base",
    ]
    assert_equal(g.node_count(), 6)
    for i in range(6):
        assert_equal(g.node(i).name, names[i])
        assert_equal(g.node(i).attributes["x"], colors[i])
    assert_equal(g.node(0).attributes["k"], String("v"))
    assert_equal(g.edge_count(), 3)
    assert_equal(g.edge(0).attributes["y"], String("blue"))
    assert_equal(g.edge(0).attributes["z"], String("7"))
    assert_equal(g.edge(2).attributes["y"], String("red"))


def test_nested_overrides_and_widths() raises:
    comptime for w in [1, 2, 4, 8, 16, 32, 64]:
        _nested[w]()
    var empty = read_graphviz("GRAPH {}")
    assert_false(empty.name)
    assert_equal(empty.topology.node_count(), 0)
    var unnamed = read_graphviz('digraph "" { a -> a -> a; }')
    assert_equal(unnamed.name.value(), String())
    assert_equal(unnamed.topology.edge_count(), 2)


def test_deep_scopes() raises:
    var s = String("graph {") + String("{") * 16000 + "a" + String("}") * 16001
    var g = read_graphviz(s)
    assert_equal(g.topology.node_count(), 1)


def test_unexpected_tokens() raises:
    var bad: List[String] = [
        "",
        "digraph",
        "x",
        "graph {",
        "graph {a -> b}",
        "digraph {a -- b}",
        "graph {} x",
        "graph { a -- }",
        "graph {node}",
        "graph {a=b=3}",
        "graph {a:b}",
        "graph {a -- {b c}}",
        "graph { subgraph a {} subgraph a {} }",
        "graph {α--}",
    ]
    var offsets = [0, 7, 0, 7, 9, 11, 9, 13, 11, 10, 8, 12, 31, 11]
    for i in range(len(bad)):
        with assert_raises(error=DOTError.syntax(offsets[i])):
            _ = read_graphviz(bad[i])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
