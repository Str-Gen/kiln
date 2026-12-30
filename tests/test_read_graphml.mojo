"""GraphML controls independent of declaration and edge index code."""
from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import (
    AdjacencyListGraph,
    SimpleUndirectedGraph,
    UndirectedEdge,
    GraphOutputEdge,
    GraphMLData,
    GraphMLKey,
    GraphMLProperties,
    GraphMLSchema,
    GraphMLScope,
    GraphMLValue,
    GraphMLReadError,
    XMLError,
    write_graphml,
    read_graphml,
)

comptime E = GraphMLReadError
comptime D = GraphMLScope
comptime V = GraphMLValue


def test_late_keys_forward_edges_and_defaults() raises:
    var s = String(
        "<graphml><graph edgedefault='directed' id='A&amp;B'>",
        "<edge source='β' target='a'><data key='x'>9</data></edge>",
        "<node id='a'><data key='label'></data></node>",
        "<edge source='β' target='a'><data key='x'>7</data></edge>",
        "<node id='β'><data key='x'>5</data></node>",
        "<data key='x'>1</data></graph>",
        (
            "<key id='x' for='all' attr.name='num'"
            " attr.type='int'><default>3</default></key>"
        ),
        (
            "<key id='label' for='node' attr.name='label'"
            " attr.type='string'><default>yes</default></key>"
        ),
        (
            "<key id='unused' for='edge' attr.name='opt'"
            " attr.type='long'/></graphml>"
        ),
    )
    var input = read_graphml[16](s)
    s.resize(0)
    var doc = input.copy()
    assert_equal(doc.property_count(), 5)
    assert_equal(doc.graph_id().value(), "A&B")
    assert_equal(len(doc.keys()), 3)
    assert_equal(doc.value(D.graph, 0, "x").value(), V.int32(1))
    assert_equal(doc.value(D.node, 0, "x").value(), V.int32(3))
    assert_false(Bool(doc.value(D.node, 0, "x", use_default=False)))
    assert_equal(doc.value(D.node, 1, "x").value(), V.int32(5))
    assert_equal(doc.value(D.edge, 0, "x").value(), V.int32(9))
    assert_equal(doc.value(D.edge, 1, "x").value(), V.int32(7))
    assert_equal(doc.value(D.node, 0, "label").value(), V.text(""))
    assert_equal(doc.value(D.node, 1, "label").value(), V.text("yes"))
    assert_false(Bool(doc.value(D.edge, 0, "unused")))
    assert_equal(doc.topology()[0].source, 1)
    assert_equal(doc.topology()[1].target, 0)
    for i in [-1, 2, Int.max]:
        with assert_raises(error=E.index()):
            _ = doc.value(D.node, i, "missing")
    with assert_raises(error=E.index()):
        _ = doc.value(D.graph, 1, "x")
    with assert_raises(error=E.lookup()):
        _ = doc.value(D.edge, 0, "label")
    with assert_raises(error=E.lookup()):
        _ = doc.value(D.node, 1, "absent")


def _bad(child: StringSpan, err: E) raises:
    var s = String(
        "<graphml><key id='x' attr.name='k' for='node' attr.type='int'/>",
        "<graph edgedefault='directed'><node id='a'/>",
        child,
        "</graph></graphml>",
    )
    with assert_raises(error=err):
        _ = read_graphml(s)


def test_errors_and_limits() raises:
    with assert_raises(error=E.xml(XMLError.no_root(0))):
        _ = read_graphml("")
    with assert_raises(error=E.xml(XMLError.byte_limit(3))):
        _ = read_graphml("αβ", max_bytes=3)
    with assert_raises(error=E.xml(XMLError.depth_limit(9))):
        _ = read_graphml("<graphml><graph/></graphml>", max_depth=1)
    with assert_raises(error=E.xml(XMLError.node_limit(0))):
        _ = read_graphml("<graphml/>", max_nodes=0)
    with assert_raises(error=E.xml(XMLError.invalid_limit())):
        _ = read_graphml("", max_nodes=-1)
    with assert_raises(error=E.graph()):
        _ = read_graphml(
            "<graphml><graph id='' edgedefault='directed'/></graphml>"
        )
    _bad("<data key='x'>1</data>", E.data(D.graph, 0, 0))
    _bad(
        "<edge source='a' target='a'><data key='x'>9</data></edge>",
        E.data(D.edge, 0, 0),
    )
    _bad(
        "<node id='b'><data key='x'>0</data><data key='x'>1</data></node>",
        E.data(D.node, 1, 1),
    )
    for v in [
        "<data/>",
        "<data key='x'/>",
        "<data key='y'>1</data>",
        "<data key='x'>7x</data>",
        "<data key='x'><b/></data>",
    ]:
        _bad(String("<node id='b'>", v, "</node>"), E.data(D.node, 1, 0))
    for bad in [
        "<hyperedge/>",
        "bad",
        "<node id='z'><graph/></node>",
        "<port/>",
    ]:
        _bad(bad, E.unsupported())
    with assert_raises(error=E.unsupported()):
        _ = read_graphml(
            "<graphml><extra/><graph edgedefault='directed'/></graphml>"
        )


@fieldwise_init
struct Values(GraphMLProperties, Movable):
    var title: GraphMLKey[String]
    var count: GraphMLKey[Int]
    var flag: GraphMLKey[Bool]
    var weight: GraphMLKey[Float64]

    def graph(mut self, mut data: GraphMLData) raises:
        data.add(self.title, String('A\r<&\t🙂"'))

    def node(mut self, vertex: Int, mut data: GraphMLData) raises:
        data.add(self.count, vertex - 3)
        data.add(self.flag, vertex % 2 == 0)

    def edge(mut self, edge: GraphOutputEdge, mut data: GraphMLData) raises:
        data.add(self.weight, Float64(edge.edge_id) + 0.25)


def _roundtrip[width: Int]() raises:
    var graph = AdjacencyListGraph(9)
    for i in range(49):
        graph.add_edge((i * 3) % 9, (i * 5) % 9)
    var schema = GraphMLSchema()
    var fields = Values(
        schema.add[String](D.graph, "a\nb"),
        schema.add[Int](D.node, "count"),
        schema.add[Bool](D.node, "even"),
        schema.add[Float64](D.edge, "weight"),
    )
    var source = String()
    write_graphml(source, graph, schema, fields)
    var doc = read_graphml[width](source)
    assert_equal(doc.keys()[0].name, "a\nb")
    assert_equal(doc.value(D.graph, 0, "key0").value(), V.text('A\r<&\t🙂"'))
    var result = doc.topology().adjacency()
    var k = 0
    for i in range(9):
        assert_equal(
            doc.value(D.node, i, "key1").value(), V.int64(Int64(i - 3))
        )
        assert_equal(
            doc.value(D.node, i, "key2").value(), V.boolean(i % 2 == 0)
        )
        assert_equal(result.out_degree(i), graph.out_degree(i))
        for j in range(result.out_degree(i)):
            assert_equal(result.neighbor_at(i, j), graph.neighbor_at(i, j))
            assert_equal(
                doc.value(D.edge, k, "key3").value(),
                V.float64(Float64(k) + 0.25),
            )
            k += 1
    assert_equal(k, 49)
    assert_equal(doc.property_count(), 68)


def test_writer_identity() raises:
    comptime for p in range(7):
        _roundtrip[1 << p]()
    var g = SimpleUndirectedGraph(
        4, [UndirectedEdge(3, 0), UndirectedEdge(2, 1)]
    )
    var source = String()
    write_graphml(source, g)
    var doc = read_graphml(source)
    assert_false(doc.topology().directed())
    assert_equal(doc.topology().adjacency().edge_count(), 4)
    var empty = read_graphml(
        "<graphml><graph edgedefault='directed'/></graphml>"
    )
    assert_false(Bool(empty.graph_id()))
    assert_equal(empty.property_count(), 0)


def test_sparse_defaults() raises:
    var n = 2048
    var source = String("<graphml>")
    for i in range(n):
        source.write(
            "<key id='k",
            i,
            "' attr.type='long' attr.name='x'><default>",
            i,
            "</default></key>",
        )
    source.write("<graph edgedefault='directed'>")
    for i in range(n):
        source.write("<node id='n", i, "'/>")
    source.write("</graph></graphml>")
    var doc = read_graphml[32](source)
    assert_equal(doc.property_count(), 0)
    for i in range(n):
        assert_equal(
            doc.value(D.node, n - i - 1, String("k", i)).value(),
            V.int64(Int64(i)),
        )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
