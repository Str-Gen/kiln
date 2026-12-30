"""Typed declarations, XML text and stable IDs across insertion and move."""
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import GraphMLSchema, GraphMLScope, GraphMLKey


def test_domains_and_types() raises:
    var s = GraphMLSchema()
    assert_equal(String(s), "")
    var k: GraphMLKey[Bool] = s.add[Bool](GraphMLScope.graph, "live")
    var node = s.add[Int32](GraphMLScope.node, "live")
    var edge = s.add[Int](GraphMLScope.edge, "live")
    assert_equal(k.id(), 0)
    assert_equal(k.scope(), GraphMLScope.graph)
    assert_equal(node.id(), 1)
    assert_equal(edge.id(), 2)
    _ = s.add[Int64](GraphMLScope.node, "age")
    _ = s.add[Float32](GraphMLScope.node, "value")
    _ = s.add[Float64](GraphMLScope.edge, "weight")
    _ = s.add[String](GraphMLScope.node, "Live")
    var expected = String(
        (
            '  <key id="key0" for="graph" attr.name="live" attr.type="boolean"'
            " />\n"
        ),
        '  <key id="key1" for="node" attr.name="live" attr.type="int" />\n',
        '  <key id="key2" for="edge" attr.name="live" attr.type="long" />\n',
        '  <key id="key3" for="node" attr.name="age" attr.type="long" />\n',
        '  <key id="key4" for="node" attr.name="value" attr.type="float" />\n',
        (
            '  <key id="key5" for="edge" attr.name="weight" attr.type="double"'
            " />\n"
        ),
        '  <key id="key6" for="node" attr.name="Live" attr.type="string" />\n',
    )
    assert_equal(len(s), 7)
    assert_equal(String(s), expected)
    with assert_raises(contains="duplicate"):
        _ = s.add[String](GraphMLScope.node, "live")
    assert_equal(String(s), expected)


def test_xml_attributes() raises:
    var s = GraphMLSchema()
    for name in ["", "a\0b", "\r\u0001", "\u000b", "é\ufffe", "\uffff"]:
        with assert_raises(contains="GraphML"):
            _ = s.add[Int](GraphMLScope.node, name)
        assert_equal(len(s), 0)
    _ = s.add[String](GraphMLScope.node, "a'\"<>&\t\r\né🙂")
    assert_equal(
        String(s),
        (
            '  <key id="key0" for="node"'
            ' attr.name="a&apos;&quot;&lt;&gt;&amp;&#9;&#13;&#10;é🙂"'
            ' attr.type="string" />\n'
        ),
    )


def test_growth_and_order() raises:
    var s = GraphMLSchema()
    var ids = List[GraphMLKey[String]]()
    var expected = String()
    for i in range(1025):
        var n = String((i * 43) % 1025)
        ids.append(s.add[String](GraphMLScope.edge, n.copy()))
        expected.write(
            '  <key id="key',
            i,
            '" for="edge" attr.name="',
            n,
            '" attr.type="string" />\n',
        )
    var moved = s^
    for i in range(1025):
        var k = ids[i].copy()
        assert_equal(k.id(), i)
        assert_equal(k.scope(), GraphMLScope.edge)
    assert_equal(String(moved), expected)
    assert_equal(moved.add[String](GraphMLScope.node, "0").id(), 1025)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
