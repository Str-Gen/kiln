"""Independent XML strings, schema isolation and repeated writer checks."""
from std.testing import TestSuite, assert_equal, assert_raises
from std.math import inf, nan
from datastructures import (
    GraphMLData,
    GraphMLSchema,
    GraphMLScope,
    write_graphml_node,
)


def test_typed_fields() raises:
    var s = GraphMLSchema()
    var a = s.add[Bool](GraphMLScope.node, "a")
    var b = s.add[Int32](GraphMLScope.node, "b")
    var c = s.add[Int64](GraphMLScope.node, "c")
    var d = s.add[Float32](GraphMLScope.node, "d")
    var e = s.add[Float64](GraphMLScope.node, "e")
    var f = s.add[String](GraphMLScope.node, "f")
    var g = s.add[Int](GraphMLScope.node, "g")
    var data = GraphMLData(s, GraphMLScope.node)
    data.add(a, True)
    data.add(b, Int32.min)
    data.add(c, Int64.max)
    data.add(e, Float64(-0.75))
    data.add(d, Float32(3.125))
    data.add(f, String("É🙂\t\n\r\"'&<>"))
    data.add(g, Int.min)
    var out = String()
    write_graphml_node(out, 301, data)
    assert_equal(
        out,
        String(
            '    <node id="n301">\n',
            '      <data key="key0">1</data>\n',
            '      <data key="key1">-2147483648</data>\n',
            '      <data key="key2">9223372036854775807</data>\n',
            '      <data key="key4">-0.75</data>\n',
            '      <data key="key3">3.125</data>\n',
            (
                "      <data"
                ' key="key5">É🙂\t\n&#13;&quot;&apos;&amp;&lt;&gt;</data>\n'
            ),
            '      <data key="key6">',
            Int.min,
            "</data>\n",
            "    </node>\n",
        ),
    )
    assert_equal(len(data), 7)
    out = ""
    data.clear()
    data.add(a, False)
    write_graphml_node(out, 0, data)
    assert_equal(
        out,
        '    <node id="n0">\n      <data key="key0">0</data>\n    </node>\n',
    )


def test_scope_and_failure() raises:
    var s = GraphMLSchema()
    var text = s.add[String](GraphMLScope.node, "name")
    var other = s.add[String](GraphMLScope.edge, "name")
    var x = s.add[Float64](GraphMLScope.node, "x")
    var y = s.add[Float32](GraphMLScope.node, "y")
    var data = GraphMLData(s, GraphMLScope.node)
    var late = s.add[String](GraphMLScope.node, "new")
    var t = GraphMLSchema()
    var foreign = t.add[String](GraphMLScope.node, "name")
    for key in [other.copy(), late.copy(), foreign.copy()]:
        with assert_raises():
            data.add(key, String("bad"))
    for v in [inf[.float64](), -inf[.float64](), nan[.float64]()]:
        with assert_raises():
            data.add(x, v)
        with assert_raises():
            data.add(y, Float32(v))
    with assert_raises():
        data.add(text, String("oops\0"))
    assert_equal(len(data), 0)
    var moved = data^
    moved.add(text, String("   "))
    with assert_raises(contains="duplicate"):
        moved.add(text, String("bad"))
    var out = String()
    with assert_raises():
        write_graphml_node(out, -1, moved)
    with assert_raises():
        write_graphml_node(out, 0, GraphMLData(s, GraphMLScope.graph))
    with assert_raises():
        write_graphml_node(out, Int.min)
    assert_equal(out, "")
    write_graphml_node(out, 2, moved)
    assert_equal(
        out,
        (
            '    <node id="n2">\n      <data key="key0">&#32;  </data>\n   '
            " </node>\n"
        ),
    )


def test_sparse_reuse() raises:
    var s = GraphMLSchema()
    var k = s.add[String](GraphMLScope.node, "k")
    var data = GraphMLData(s, GraphMLScope.node)
    var out = String()
    var expected = String()
    for i in range(512):
        data.clear()
        if i % 2:
            data.add(k, String(""))
        expected.write('    <node id="n', i, '">\n')
        if i % 2:
            expected.write('      <data key="key0"></data>\n')
        expected.write("    </node>\n")
        write_graphml_node(out, i, data)
    assert_equal(out, expected)
    out = ""
    write_graphml_node(out, 0)
    assert_equal(out, '    <node id="n0">\n    </node>\n')


def _span_cases[width: Int]() raises:
    var s = GraphMLSchema()
    var key = s.add[String](GraphMLScope.node, "label")
    var record = GraphMLData(s, GraphMLScope.node)
    var scalar = GraphMLData(s, GraphMLScope.node)
    var base = String()
    for _ in range(10):
        base.write(" xx\"x<xxxx''>\rxxx&xxx\t\n  x")
    var text = StringSpan(base)
    for offset in range(65):
        for size in range(133):
            record.clear()
            scalar.clear()
            var piece = text[byte = offset : offset + size]
            record.add_text[width](key, piece)
            scalar.add_text[1](key, piece)
            var one = String()
            var two = String()
            write_graphml_node(one, 7, record)
            write_graphml_node(two, 7, scalar)
            assert_equal(one, two)
    for i in range(131):
        var padding = String()
        padding.resize(i, 32)
        for word in ["", "é→\uFEFF🙂", "\t\r\n", "&'<>", "\uFFFD"]:
            var input = String(padding, word, padding)
            record.clear()
            scalar.clear()
            record.add_text[width](key, input)
            scalar.add_text[1](key, input)
            var one = String()
            var two = String()
            write_graphml_node(one, 0, record)
            write_graphml_node(two, 0, scalar)
            assert_equal(one, two)
        record.clear()
        for bad in ["\0", "\uFFFF", "\uFFFE", "\u000B"]:
            var input = String(padding, bad, padding)
            with assert_raises(contains="GraphML"):
                record.add_text[width](key, input)
            assert_equal(len(record), 0)


def test_span_content() raises:
    comptime for p in range(7):
        _span_cases[1 << p]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
