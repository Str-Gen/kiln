"""Declarations follow XML order. Index by lexical id and parse strict values."""
from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import (
    GraphMLKeys,
    GraphMLReadError,
    GraphMLType,
    GraphMLValue,
    GraphMLScope,
    read_property_xml,
    GraphMLSchema,
)

comptime T = GraphMLType
comptime V = GraphMLValue
comptime E = GraphMLReadError


def test_key_order_and_defaults() raises:
    var s = String(
        "<graphml><key id='b' attr.name='amount' attr.type='int' for='node'>",
        (
            "<default>-3</default></key><graph/><key id='é' attr.name='amount'"
            " attr.type='string'>"
        ),
        "<default>a&amp;<!--c-->b</default></key>",
        "<key id='a' attr.name='q' attr.type='boolean' for='edge'/></graphml>",
    )
    var tree = read_property_xml(s)
    var keys = GraphMLKeys(tree)
    _ = tree.erase(tree.child(tree.root(), 0))
    assert_equal(len(keys), 3)
    assert_equal(keys[0].id, "b")
    assert_equal(keys[0].dtype, T.int32)
    assert_equal(keys[0].default_value.value(), V.int32(-3))
    assert_true(keys[0].accepts(GraphMLScope.node))
    assert_false(keys[0].accepts(GraphMLScope.graph))
    assert_equal(keys[1].default_value.value(), V.text("a&b"))
    assert_equal(keys.index("é").value(), 1)
    assert_false(Bool(keys.index("É")))
    assert_true(keys[1].accepts(GraphMLScope.edge))
    assert_true(keys[1].accepts(GraphMLScope.node))
    assert_true(keys[1].accepts(GraphMLScope.graph))
    assert_false(Bool(keys[2].default_value))
    var clone = keys.copy()
    assert_equal(clone[clone.index("a").value()].name, "q")
    for bad in [-1, 3, Int.max]:
        with assert_raises(error=E.index()):
            _ = keys[bad]
    assert_equal(len(GraphMLKeys(read_property_xml("<graphml/>"))), 0)


def test_typed_values() raises:
    assert_equal(T.boolean.parse("true"), V.boolean(True))
    assert_equal(T.boolean.parse("0"), V.boolean(False))
    assert_equal(T.boolean.parse("1"), V.boolean(True))
    assert_equal(T.boolean.parse("false"), V.boolean(False))
    assert_equal(T.int32.parse("-2147483648"), V.int32(Int32.min))
    assert_equal(T.int32.parse("+2147483647"), V.int32(Int32.max))
    assert_equal(T.int64.parse("-9223372036854775808"), V.int64(Int64.min))
    assert_equal(T.int64.parse("9223372036854775807"), V.int64(Int64.max))
    assert_equal(T.float32.parse("-.25e1"), V.float32(-2.5))
    assert_equal(T.float64.parse("+1.25E+2"), V.float64(125))
    assert_equal(T.text.parse(""), V.text(""))
    assert_equal(T.text.parse(" α "), V.text(" α "))
    for ty in [T.boolean, T.int32, T.int64, T.float32, T.float64]:
        for bad in [
            "",
            " 1",
            "1 ",
            "+-1",
            "++1",
            "+",
            "1x",
            "NaN",
            "Inf",
            "1e9999",
        ]:
            with assert_raises(error=E.value()):
                _ = ty.parse(bad)
    for bad in ["2", "True", "yes", "-1", "+1"]:
        with assert_raises(error=E.value()):
            _ = T.boolean.parse(bad)
    for bad in ["-2147483649", "2147483648", "1.0"]:
        with assert_raises(error=E.value()):
            _ = T.int32.parse(bad)
    for bad in ["-9223372036854775809", "9223372036854775808"]:
        with assert_raises(error=E.value()):
            _ = T.int64.parse(bad)
    for bad in ["1e60", "1e-60"]:
        with assert_raises(error=E.value()):
            _ = T.float32.parse(bad)


def test_rejected_keys() raises:
    var wrong = read_property_xml("<wrong/>")
    with assert_raises(error=E.envelope()):
        _ = GraphMLKeys(wrong)
    var first = String("<key id='k' attr.type='long' attr.name='x'/>")
    for bad in [
        "<key/>",
        "<key id='d' attr.type='int'/>",
        "<key id='' attr.name='x' attr.type='long'/>",
        "<key id='s' attr.name='n' attr.type='char'/>",
        "<key id='s' attr.name='' attr.type='int'/>",
        "<key id='s' for='port' attr.name='n' attr.type='int'/>",
        "<key id='s' attr.name='n' attr.type='int'><default>9x</default></key>",
        (
            "<key id='s' attr.name='n'"
            " attr.type='string'><default/><default/></key>"
        ),
        (
            "<key id='s' attr.name='n'"
            " attr.type='string'><default><x/></default></key>"
        ),
        "<key id='s' attr.name='n' attr.type='string'>text</key>",
    ]:
        var t = read_property_xml(String("<graphml>", first, bad, "</graphml>"))
        with assert_raises(error=E.key(1)):
            _ = GraphMLKeys(t)
    var dup = read_property_xml(String("<graphml>", first, first, "</graphml>"))
    with assert_raises(error=E.duplicate_key(1)):
        _ = GraphMLKeys(dup)


def test_writer_and_dictionary() raises:
    var schema = GraphMLSchema()
    var model = Dict[String, Int]()
    for i in range(1025):
        _ = schema.add[String](GraphMLScope.node, String("name&", i))
        model[String("key", i)] = i
    var source = String("<graphml>", schema, "</graphml>")
    var keys = GraphMLKeys(read_property_xml(source))
    for k in model.items():
        var i = keys.index(k.key).value()
        assert_equal(i, k.value)
        assert_equal(keys[i].name, String("name&", i))
        assert_equal(keys[i].dtype, T.text)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
