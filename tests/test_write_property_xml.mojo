"""Compare emitted bytes, canonical shapes, structural limits and depth."""
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    PropertyTree,
    PropertyKind,
    SlotKey,
    read_property_xml,
    write_property_xml,
    XMLError,
)


def _same(a: PropertyTree, b: PropertyTree) raises:
    assert_equal(len(a), len(b))
    var stack: List[Tuple[SlotKey, SlotKey]] = [(a.root(), b.root())]
    while stack:
        var (x, y) = stack.pop()
        assert_equal(a.key(x), b.key(y))
        assert_equal(a.value(x), b.value(y))
        assert_equal(a.kind(x), b.kind(y))
        assert_equal(a.child_count(x), b.child_count(y))
        for i in range(a.child_count(x)):
            stack.append((a.child(x, i), b.child(y, i)))


def test_exact_bytes_and_limits() raises:
    var s = String(
        "<!--a--><α x='&#9;&#10;&#13;&apos;&amp;&lt;&gt;&quot;'><b></b>",
        "<![CDATA[<a&]]>&#13;\n \t<!--é--><z k=''/></α><!--z-->",
    )
    var t = read_property_xml(s)
    var want = String(
        '<!--a--><α x="&#9;&#10;&#13;&apos;&amp;&lt;&gt;&quot;"><b/>',
        '&lt;a&amp;&#13;\n \t<!--é--><z k=""/></α><!--z-->',
    )
    var result = String('<?xml version="1.0" encoding="utf-8"?>\n', want)
    assert_equal(write_property_xml(t, declaration=False), want)
    for n in range(result.byte_length()):
        with assert_raises(error=XMLError.output_limit()):
            _ = write_property_xml[16](t, max_bytes=n)
    assert_equal(
        write_property_xml[16](t, max_bytes=result.byte_length()), result
    )
    _same(t, read_property_xml(result))
    with assert_raises(error=XMLError.invalid_limit()):
        _ = write_property_xml(t, max_bytes=-1)
    var tag = read_property_xml("<x/>")
    assert_equal(
        write_property_xml(tag, declaration=False, max_bytes=4), "<x/>"
    )


def _bad(t: PropertyTree) raises:
    with assert_raises(error=XMLError.invalid_tree()):
        _ = write_property_xml[32](t)


def test_invalid_shapes() raises:
    _bad(PropertyTree())
    _bad(PropertyTree("oops"))
    for name in [
        "",
        "9",
        "x y",
        "<xmltext>",
        "<xmlcomment>",
        "<xmlattr>",
        "\u0300a",
    ]:
        var t = PropertyTree()
        _ = t.append(t.root(), String(name))
        _bad(t)
    var t = PropertyTree()
    var x = t.append(t.root(), "x")
    t.set_kind(x, PropertyKind.array)
    _bad(t)
    t.set_kind(x, PropertyKind.automatic)
    t.set_value(x, "v")
    _bad(t)
    t.set_value(x, "")
    var text = t.append(x, "<xmltext>")
    _bad(t)
    t.set_value(text, "a")
    var second = t.append(x, "<xmltext>", "b")
    _bad(t)
    _ = t.erase(second)
    _ = t.append(x, "<xmlattr>")
    _bad(t)
    _ = t.append(t.root(), "x")
    _bad(t)
    for key in ["<xmltext>", "<xmlcomment>"]:
        var u = PropertyTree()
        var y = u.append(u.root(), "y")
        var z = u.append(y, String(key), "ok")
        _ = u.append(z, "child")
        _bad(u)
    var v = read_property_xml("<x/>")
    _ = v.append(v.root(), "y")
    _bad(v)
    var attrs = PropertyTree()
    var r = attrs.append(attrs.root(), "r")
    var a = attrs.append(r, "<xmlattr>")
    _bad(attrs)
    var k = attrs.append(a, "k", "v")
    var dup = attrs.append(a, "k", "w")
    _bad(attrs)
    _ = attrs.erase(dup)
    _ = attrs.append(k, "nested")
    _bad(attrs)


def test_invalid_characters() raises:
    for s in ["a--b", "--", "abc-", "\r", "\0", "\uffff"]:
        var tree = read_property_xml("<x/>")
        _ = tree.append(tree.root(), "<xmlcomment>", String(s))
        _bad(tree)
    for cp in [0, 11, 0xFFFE, 0xFFFF]:
        var t = read_property_xml("<x a='ok'>a</x>")
        var x = t.child(t.root(), 0)
        var a = t.child(t.child(x, 0), 0)
        t.set_value(a, chr(cp))
        _bad(t)
        t.set_value(a, "ok")
        t.set_value(t.child(x, 1), chr(cp))
        _bad(t)


def _samples[width: Int]() raises:
    var alphabet: List[String] = [
        "α",
        "🙂",
        "&",
        "<",
        ">",
        '"',
        "'",
        "\t",
        "\r",
        "\n",
        "]",
        " ",
    ]
    for n in range(132):
        var tree = PropertyTree()
        var r = tree.append(tree.root(), "名")
        var a = tree.append(r, "<xmlattr>")
        var value = String("a") * n
        for i in range(17):
            value.write(alphabet[(i * 7 + n) % len(alphabet)])
        _ = tree.append(a, "k", value.copy())
        _ = tree.append(r, "<xmltext>", value.copy())
        _ = tree.append(r, "<xmlcomment>", "")
        _ = tree.append(r, "<xmltext>", "]]>")
        var result = write_property_xml[width](tree)
        assert_equal(result, write_property_xml[1](tree))
        _same(tree, read_property_xml[16](result))


def test_widths_and_tails() raises:
    comptime for p in range(7):
        _samples[1 << p]()


def test_deep_tree() raises:
    var n = 12000
    var s = String("<x>") * n + String("<y/>") + String("</x>") * n
    var tree = read_property_xml(s, max_depth=n + 1)
    assert_equal(write_property_xml[64](tree, declaration=False), s)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
