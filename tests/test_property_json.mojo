from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    PropertyTree,
    PropertyKind,
    PropertyPath,
    JSONDocument,
    JSONKind,
    JSONDuplicates,
    project_json,
    write_property_json,
)


def _read(s: StringSpan) raises -> PropertyTree:
    var doc = JSONDocument(s.as_bytes(), duplicates=JSONDuplicates.preserve)
    return project_json(doc)


def test_projection_and_quoting() raises:
    var tree = _read(
        '{"list":[1.20e-6,null,true,false,"A"],"x":{},"x":[],"":""}'
    )
    var expected = String(
        '{"list":["1.20e-6","null","true","false","A"],"x":{},"x":[],"":""}'
    )
    assert_equal(write_property_json(tree), expected)
    var a = tree.child(tree.root(), 0)
    assert_equal(tree.kind(a), PropertyKind.array)
    assert_equal(tree.value(tree.find(a, "", 1).value()), "null")
    assert_equal(
        tree.kind(tree.find(tree.root(), "x", 1).value()), PropertyKind.array
    )
    assert_equal(write_property_json(_read(expected)), expected)
    assert_equal(write_property_json(_read("null")), '"null"')
    assert_equal(write_property_json(_read('""')), '""')
    assert_equal(write_property_json(_read("[]")), "[]")
    assert_equal(write_property_json(_read("{}")), "{}")
    assert_equal(write_property_json(PropertyTree()), "{}")
    assert_equal(write_property_json(PropertyTree("yes")), '"yes"')
    var auto = PropertyTree()
    _ = auto.append(auto.root(), "", "one")
    _ = auto.append(auto.root(), "", "two")
    assert_equal(write_property_json(auto), '["one","two"]')


def test_unicode_control_and_budget() raises:
    var tree = _read(
        '{"\\u0061\\u0000\\t":"\\uD834\\uDD1E\\n\\b\\f\\r\\"\\u001f\\\\/"}'
    )
    var expected = String('{"a\\u0000\\t":"𝄞\\n\\b\\f\\r\\"\\u001f\\\\/"}')
    var text = write_property_json(tree, max_bytes=expected.byte_length())
    assert_equal(text, expected)
    with assert_raises():
        _ = write_property_json(tree, max_bytes=expected.byte_length() - 1)
    var doc = JSONDocument(text.as_bytes())
    var i = tree.child(tree.root(), 0)
    assert_equal(doc.key(0, 0), tree.key(i))
    assert_equal(doc.text(doc.child(0, 0)), tree.value(i))


def test_rejected_shapes_and_deep_arrays() raises:
    for fault in range(4):
        var tree = PropertyTree()
        _ = tree.append(tree.root(), "a", "b")
        match fault:
            case 0:
                _ = tree.append(tree.root(), "")
            case 1:
                tree.set_value(tree.root(), "x")
            case 2:
                tree.set_kind(tree.root(), PropertyKind.array)
            case _:
                tree.set_kind(tree.root(), PropertyKind.text)
        with assert_raises():
            _ = write_property_json(tree)
        assert_equal(tree.value(tree.child(tree.root(), 0)), "b")
    var levels = 6000
    var tree = PropertyTree()
    var i = tree.root()
    for _ in range(levels):
        i = tree.append(i, "")
    tree.set_value(i, "leaf")
    var text = write_property_json(tree, max_depth=levels)
    assert_equal(text.byte_length(), 2 * levels + 6)
    with assert_raises():
        _ = write_property_json(tree, max_depth=levels - 1)
    with assert_raises():
        _ = write_property_json(tree, max_depth=-1)
    var doc = JSONDocument(text.as_bytes(), max_depth=levels)
    assert_equal(len(doc), levels + 1)
    assert_equal(doc.kind(levels), JSONKind.string)
    assert_equal(write_property_json(project_json(doc), max_depth=levels), text)


def test_escape_groups_and_tails() raises:
    for n in range(130):
        var key = String("λ")
        var data = String()
        for _ in range(n):
            key.write("a")
            data.write("β")
        data.write('\n"\\\u0000')
        for _ in range(73):
            data.write("a")
        var tree = PropertyTree()
        _ = tree.append(tree.root(), key, data)
        var expected = write_property_json(tree)
        var doc = JSONDocument(expected.as_bytes())
        assert_equal(doc.key(0, 0), key)
        assert_equal(doc.text(1), data)
        comptime for w in [2, 4, 8, 16, 32, 64]:
            assert_equal(write_property_json[w](tree), expected)
            with assert_raises():
                _ = write_property_json[w](
                    tree, max_bytes=expected.byte_length() - 1
                )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
