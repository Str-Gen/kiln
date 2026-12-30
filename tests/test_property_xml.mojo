"""Ordered XML trees, unique attributes, depth and input bounds."""
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import read_property_xml, PropertyKind, XMLError


def test_owned_mixed_content() raises:
    var s = String(
        "\ufeff<?xml version='1.0'?>\r\n<!--a--><doc a='a\nb&#9;' b=\"&lt;\">",
        (
            "é<![CDATA[&amp;]]>Z<b/>   <b"
            " k=''/>a<![CDATA[]]>b<!---->c</doc>\t<!--z-->"
        ),
    )
    var tree = read_property_xml[16](s)
    s.resize(0)
    var root = tree.root()
    assert_equal(tree.child_count(root), 3)
    assert_equal(tree.value(tree.child(root, 0)), "a")
    assert_equal(tree.value(tree.child(root, 2)), "z")
    var doc = tree.child(root, 1)
    assert_equal(tree.key(doc), "doc")
    assert_equal(tree.value(doc), "")
    var keys: List[String] = [
        "<xmlattr>",
        "<xmltext>",
        "b",
        "<xmltext>",
        "b",
        "<xmltext>",
        "<xmlcomment>",
        "<xmltext>",
    ]
    var values: List[String] = ["", "é&amp;Z", "", "   ", "", "ab", "", "c"]
    assert_equal(tree.child_count(doc), len(keys))
    for j in range(len(keys)):
        var at = tree.child(doc, j)
        assert_equal(tree.key(at), keys[j])
        assert_equal(tree.value(at), values[j])
        assert_equal(tree.kind(at), PropertyKind.automatic)
        assert_true(tree.parent(at).value() == doc)
    var attrs = tree.child(doc, 0)
    assert_equal(tree.child_count(attrs), 2)
    assert_equal(tree.key(tree.child(attrs, 0)), "a")
    assert_equal(tree.value(tree.child(attrs, 0)), "a b\t")
    assert_equal(tree.value(tree.child(attrs, 1)), "<")
    assert_true(tree.find(doc, "b", 1).value() == tree.child(doc, 4))


def _bad(
    s: StringSpan,
    err: XMLError,
    nodes: Int = 100,
    depth: Int = 100,
    cap: Int = 1000,
) raises:
    with assert_raises(error=err):
        _ = read_property_xml[8](
            s, max_nodes=nodes, max_depth=depth, max_bytes=cap
        )


def test_errors_and_limits() raises:
    _bad("", XMLError.no_root(0))
    _bad(" <!--x--> ", XMLError.no_root(10))
    _bad("<x><y/>", XMLError.missing_close(7))
    _bad("</x>", XMLError.mismatched_close(0))
    _bad("<é></e>", XMLError.mismatched_close(4))
    _bad("<a><b></a>", XMLError.mismatched_close(6))
    _bad("<x/> <y/>", XMLError.multiple_roots(5))
    _bad("<x/>\t&#32;", XMLError.outside(5))
    _bad("<![CDATA[]]><x/>", XMLError.outside(0))
    _bad("\ntext<x/>", XMLError.outside(1))
    _bad("<a b='1' b='2'/>", XMLError.duplicate_attribute(9))
    _bad("<a b='<'/>", XMLError.markup(6))
    _bad("<a>]]></a>", XMLError.markup(3))
    _bad("<a>é&xyz;</a>", XMLError.reference(5))
    _bad("<a><![CDATA[\0]]></a>", XMLError.character(12))
    _bad("<a><!--a\0--></a>", XMLError.character(8))
    _bad("<!DOCTYPE x SYSTEM 'missing'><x/>", XMLError.unsupported(0))
    _bad("<x/>", XMLError.invalid_limit(), -1)
    _bad("<x/>", XMLError.invalid_limit(), 1, -1)
    _bad("", XMLError.invalid_limit(), 0, 0, -1)
    _bad("<α/>", XMLError.byte_limit(2), 0, 0, 2)
    _bad("<x/>", XMLError.depth_limit(0), 1, 0)
    _bad("<x><y/></x>", XMLError.depth_limit(3), 2, 1)
    _bad("<x/>", XMLError.node_limit(0), 0)
    for n in [1, 2]:
        _bad("<x a=''/>", XMLError.node_limit(3), n)
    _bad("<x a=''>y</x>", XMLError.node_limit(8), 3)
    _bad("<x><!--z--></x>", XMLError.node_limit(3), 1)
    assert_equal(
        len(read_property_xml("<α/>", max_bytes=5, max_depth=1, max_nodes=1)), 2
    )
    assert_equal(len(read_property_xml("<x><![CDATA[]]></x>", max_nodes=1)), 2)
    assert_equal(
        len(read_property_xml("<x>a<![CDATA[b]]>c</x>", max_nodes=2)), 3
    )


def _records[width: Int]() raises:
    for mask in range(256):
        var source = String("<r>")
        var want = List[String]()
        for i in range(8):
            if (mask >> i) & 1:
                source.write("<n a='", i, "'/>")
                want.append(String())
            else:
                source.write("&#", 65 + i, ";")
                if not want or not want[len(want) - 1]:
                    want.append(chr(65 + i))
                else:
                    want[len(want) - 1].write(chr(65 + i))
        source.write("</r>")
        var tree = read_property_xml[width](source)
        var r = tree.child(tree.root(), 0)
        assert_equal(tree.child_count(r), len(want))
        for i in range(len(want)):
            var at = tree.child(r, i)
            assert_equal(tree.key(at), "<xmltext>" if want[i] else "n")
            assert_equal(tree.value(at), want[i])


def test_scalar_and_vector() raises:
    comptime for p in range(7):
        _records[1 << p]()


def test_deep_wide_and_long() raises:
    var n = 12000
    var source = String("<n>") * n + String("</n>") * n
    var tree = read_property_xml[32](source, max_depth=n)
    assert_equal(len(tree), n + 1)
    var cursor = tree.root()
    for _ in range(n):
        cursor = tree.child(cursor, 0)
        assert_equal(tree.key(cursor), "n")
    var tag = String("<r")
    for j in range(1025):
        tag.write(" k", j, "='", j, "'")
    var count = tag.byte_length()
    var wide = read_property_xml(String(tag, "/>"))
    var attrs = wide.child(wide.child(wide.root(), 0), 0)
    assert_equal(wide.child_count(attrs), 1025)
    assert_equal(wide.value(wide.find(attrs, "k1000").value()), "1000")
    with assert_raises(error=XMLError.duplicate_attribute(count + 1)):
        _ = read_property_xml(String(tag, " k12='x'/>"))
    var joined = read_property_xml(
        String("<n>", String("<![CDATA[z]]>") * n, "</n>"), max_nodes=2
    )
    assert_equal(
        joined.value(joined.child(joined.child(joined.root(), 0), 0)),
        String("z") * n,
    )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
