"""Local endpoint checks and row identity independent of incidence order."""
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    GraphMLData,
    GraphMLSchema,
    GraphMLScope,
    GraphOutputEdge,
    write_graphml_edge,
)


def test_all_endpoints_and_repeated_pairs() raises:
    var s = GraphMLSchema()
    _ = s.add[String](GraphMLScope.node, "label")
    var k = s.add[Int](GraphMLScope.edge, "value")
    var values = GraphMLData(s, GraphMLScope.edge)
    var expected = String()
    var actual = String()
    for i in range(2048):
        var u = (i // 2) % 32
        var v = i // 64
        var edge = GraphOutputEdge(u, v, i)
        values.clear()
        values.add(k, i - 57)
        write_graphml_edge(actual, 32, edge, values)
        expected.write(
            '    <edge id="e',
            i,
            '" source="n',
            u,
            '" target="n',
            v,
            '">\n',
            '      <data key="key1">',
            i - 57,
            "</data>\n    </edge>\n",
        )
        assert_equal(len(values), 1)
    assert_equal(actual, expected)


def test_bare_and_empty() raises:
    var s = GraphMLSchema()
    var data = GraphMLData(s, GraphMLScope.edge)
    var out = String()
    var loop = GraphOutputEdge(0, 0, Int.max)
    write_graphml_edge(out, 1, loop)
    var expected = String(
        '    <edge id="e', Int.max, '" source="n0" target="n0">\n    </edge>\n'
    )
    assert_equal(out, expected)
    write_graphml_edge(out, 1, loop, data)
    assert_equal(out, expected + expected)
    out = ""
    var e = GraphOutputEdge(Int.max - 1, 0, 1)
    write_graphml_edge(out, Int.max, e)
    assert_equal(
        out,
        String(
            '    <edge id="e1" source="n',
            Int.max - 1,
            '" target="n0">\n    </edge>\n',
        ),
    )


def test_rejection_precedes_output() raises:
    var s = GraphMLSchema()
    var values = GraphMLData(s, GraphMLScope.edge)
    var out = String("prefix")
    var edge = GraphOutputEdge(0, 0, 0)
    for n in [Int.min, -1, 0]:
        with assert_raises():
            write_graphml_edge(out, n, edge, values)
    for tag in [GraphMLScope.node, GraphMLScope.graph]:
        with assert_raises():
            write_graphml_edge(out, 1, edge, GraphMLData(s, tag))
    for bad in [Int.min, -1, 4, Int.max]:
        with assert_raises():
            write_graphml_edge(out, 4, GraphOutputEdge(0, bad, 0))
        with assert_raises():
            write_graphml_edge(out, 4, GraphOutputEdge(bad, 0, 1), values)
        if bad < 0:
            with assert_raises():
                write_graphml_edge(out, 4, GraphOutputEdge(0, 0, bad), values)
    assert_equal(out, "prefix")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
