"""Whole document fixtures independent of the standalone record helpers."""
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    AdjacencyListGraph,
    SimpleUndirectedGraph,
    UndirectedEdge,
    GraphOutputEdge,
    GraphMLSchema,
    GraphMLScope,
    GraphMLKey,
    GraphMLProperties,
    GraphMLData,
    write_graphml,
)


def _head() -> String:
    return String(
        '<?xml version="1.0" encoding="UTF-8"?>\n',
        '<graphml xmlns="http://graphml.graphdrawing.org/xmlns" ',
        'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" ',
        'xsi:schemaLocation="http://graphml.graphdrawing.org/xmlns ',
        'http://graphml.graphdrawing.org/xmlns/1.0/graphml.xsd">\n',
    )


def _open(kind: StringSpan) -> String:
    return String(
        '  <graph id="G" edgedefault="',
        kind,
        (
            '" parse.nodeids="canonical" parse.edgeids="canonical"'
            ' parse.order="nodesfirst">\n'
        ),
    )


def test_empty_and_undirected() raises:
    var out = String()
    write_graphml(out, AdjacencyListGraph())
    assert_equal(
        out, String(_head(), _open("directed"), "  </graph>\n</graphml>\n")
    )
    var g = SimpleUndirectedGraph(
        3, [UndirectedEdge(2, 0), UndirectedEdge(0, 2)]
    )
    out = "#"
    write_graphml(out, g)
    assert_equal(
        out,
        String(
            "#",
            _head(),
            _open("undirected"),
            '    <node id="n0">\n    </node>\n',
            '    <node id="n1">\n    </node>\n',
            '    <node id="n2">\n    </node>\n',
            '    <edge id="e0" source="n0" target="n2">\n    </edge>\n',
            "  </graph>\n</graphml>\n",
        ),
    )


@fieldwise_init
struct Inspector(GraphMLProperties, Movable):
    var title: GraphMLKey[String]
    var name: GraphMLKey[Int]
    var arc: GraphMLKey[String]
    var trace: List[Int]

    def graph(mut self, mut fields: GraphMLData) raises:
        self.trace.append(-1)
        assert_equal(len(fields), 0)
        fields.add(self.title, String("A & B"))

    def node(mut self, v: Int, mut fields: GraphMLData) raises:
        self.trace.append(v)
        assert_equal(len(fields), 0)
        if v != 1:
            fields.add(self.name, v * 11)

    def edge(mut self, e: GraphOutputEdge, mut fields: GraphMLData) raises:
        assert_equal(len(fields), 0)
        self.trace.append(10 + e.edge_id)
        fields.add(self.arc, String(e.source, "→", e.target))


def test_ids_and_data() raises:
    var s = GraphMLSchema()
    var a = s.add[String](GraphMLScope.graph, "a")
    var b = s.add[Int](GraphMLScope.node, "b")
    var c = s.add[String](GraphMLScope.edge, "c")
    var policy = Inspector(a^, b^, c^, [])
    for mask in range(512):
        policy.trace.clear()
        var g = AdjacencyListGraph(3)
        var log = List[Tuple[Int, Int]]()
        for i in range(9):
            var j = (5 * i + 2) % 9
            if (mask >> j) & 1:
                for _ in range(1 + j % 2):
                    g.add_edge(j // 3, j % 3)
                    log.append((j // 3, j % 3))
        var out = String()
        write_graphml(out, g.to_csr(), s, policy)
        var expected = String(
            _head(),
            (
                '  <key id="key0" for="graph" attr.name="a" attr.type="string"'
                " />\n"
            ),
            '  <key id="key1" for="node" attr.name="b" attr.type="long" />\n',
            '  <key id="key2" for="edge" attr.name="c" attr.type="string" />\n',
            _open("directed"),
            '   <data key="key0">A &amp; B</data>\n',
        )
        var trace: List[Int] = [-1]
        for v in range(3):
            trace.append(v)
            expected.write('    <node id="n', v, '">\n')
            if v != 1:
                expected.write('      <data key="key1">', 11 * v, "</data>\n")
            expected.write("    </node>\n")
        var count = 0
        for u in range(3):
            for pair in log:
                if pair[0] != u:
                    continue
                trace.append(10 + count)
                expected.write(
                    '    <edge id="e',
                    count,
                    '" source="n',
                    u,
                    '" target="n',
                    pair[1],
                    '">\n',
                    '      <data key="key2">',
                    u,
                    "→",
                    pair[1],
                    "</data>\n    </edge>\n",
                )
                count += 1
        expected.write("  </graph>\n</graphml>\n")
        assert_equal(out, expected)
        assert_equal(policy.trace, trace)


@fieldwise_init
struct Fault(GraphMLProperties, Movable):
    var foreign: GraphMLSchema
    var calls: Int
    var replace: Bool

    def node(mut self, v: Int, mut data: GraphMLData) raises:
        self.calls += 1
        if v == 1:
            if self.replace:
                data = GraphMLData(self.foreign, GraphMLScope.node)
            else:
                raise Error("GraphML callback failed")


def test_no_partial_record() raises:
    var s = GraphMLSchema()
    for change in [False, True]:
        var policy = Fault(GraphMLSchema(), 0, change)
        var out = String()
        with assert_raises(contains="GraphML"):
            write_graphml(out, AdjacencyListGraph(4), s, policy)
        assert_equal(policy.calls, 2)
        assert_equal(
            out,
            String(
                _head(), _open("directed"), '    <node id="n0">\n    </node>\n'
            ),
        )


@fieldwise_init
struct Halt(GraphMLProperties, Movable):
    var graph_calls: Int
    var edge_calls: Int
    var abort_graph: Bool

    def graph(mut self, mut fields: GraphMLData) raises:
        self.graph_calls += 1
        if self.abort_graph:
            raise Error("graph rejected")

    def edge(mut self, edge: GraphOutputEdge, mut fields: GraphMLData) raises:
        self.edge_calls += 1
        if edge.edge_id == 1:
            raise Error("edge rejected")


def test_graph_and_edge_failures() raises:
    var s = GraphMLSchema()
    var p = Halt(0, 0, True)
    var g = AdjacencyListGraph()
    var out = String()
    with assert_raises(contains="graph rejected"):
        write_graphml(out, g, s, p)
    assert_equal(out, _head())
    assert_equal(p.graph_calls, 1)
    g = AdjacencyListGraph(1)
    for _ in range(3):
        g.add_edge(0, 0)
    p.abort_graph = False
    out = ""
    with assert_raises(contains="edge rejected"):
        write_graphml(out, g, s, p)
    assert_equal(p.graph_calls, 2)
    assert_equal(p.edge_calls, 2)
    assert_equal(
        out,
        String(
            _head(),
            _open("directed"),
            '    <node id="n0">\n    </node>\n',
            '    <edge id="e0" source="n0" target="n0">\n    </edge>\n',
        ),
    )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
