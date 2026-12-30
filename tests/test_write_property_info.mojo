"""INFO spelling, round trips, depth, limits and structure preservation."""
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import (
    PropertyTree,
    PropertyKind,
    INFOError,
    write_property_info,
    read_property_info,
)


def _error(
    tree: PropertyTree,
    expected: INFOError,
    indent: Int = 4,
    limit: Int = Int.max,
) raises:
    var caught = False
    try:
        _ = write_property_info(tree, indent=indent, max_bytes=limit)
    except e:
        caught = True
        assert_equal(e, expected)
    assert_true(caught)


def test_golden_output() raises:
    var tree = PropertyTree()
    var root = tree.root()
    assert_equal(write_property_info(tree, max_bytes=0), "")
    var group = tree.append(root, "first", "a; b", kind=PropertyKind.array)
    _ = tree.append(group, "", "東京")
    var nest = tree.append(group, "x")
    _ = tree.append(nest, "x", "\n\r")
    _ = tree.append(root, "first")
    _ = tree.append(root, "#include", "local")
    _ = tree.append(root, "one two", "\\file")
    var expected = String(
        'first "a; b"\n{\n    "" 東京\n    x\n    {\n',
        '        x \\n\\r\n    }\n}\nfirst ""\n"#include" local\n',
        '"one two" "\\\\file"\n',
    )
    assert_equal(write_property_info(tree), expected)
    assert_equal(
        write_property_info(tree, max_bytes=expected.byte_length()), expected
    )
    for n in range(expected.byte_length()):
        _error(tree, INFOError.output_limit(), 4, n)
    assert_true(tree.contains(nest))
    assert_equal(tree.kind(group), PropertyKind.array)
    var restored = read_property_info(expected)
    assert_equal(
        tree.key(group), restored.key(restored.child(restored.root(), 0))
    )
    assert_equal(write_property_info(restored), expected)
    _error(tree, INFOError.output_limit(), Int.max, 80)
    _error(tree, INFOError.invalid_limit(), -1)
    _error(tree, INFOError.invalid_limit(), 4, -1)
    var invalid = PropertyTree("cannot encode")
    _error(invalid, INFOError.root_value())
    _error(invalid, INFOError.invalid_limit(), -1)


def _strings() -> List[String]:
    return [
        "",
        "a",
        "has space",
        " # ",
        "#include",
        "##",
        "{}",
        ";",
        '"',
        "a\t",
        "\\plain",
        "\0",
        "\n",
        "\r",
        "\x07",
        "\x08",
        "\x0b",
        "\x0c",
        "\x01",
        "🙂",
        "東京",
        "x\\",
        'a\\"b',
        "\\",
        "'",
    ]


def _pairs[width: Int](tree: PropertyTree, expected: StringSpan) raises:
    var encoded = write_property_info[width](tree, indent=0)
    assert_equal(encoded, expected)
    var got = read_property_info[width](encoded)
    assert_equal(len(got), len(tree))
    var values = _strings()
    var i = 0
    for name in values:
        for value in values:
            var at = got.child(got.root(), i)
            assert_equal(got.key(at), name)
            assert_equal(got.value(at), value)
            i += 1


def test_cross_product() raises:
    var tree = PropertyTree()
    var values = _strings()
    for name in values:
        for value in values:
            _ = tree.append(tree.root(), name.copy(), value.copy())
    var expected = write_property_info(tree)
    comptime for p in range(7):
        _pairs[1 << p](tree, expected)


def test_deep_and_long() raises:
    var tree = PropertyTree()
    var pos = tree.root()
    for _ in range(12000):
        pos = tree.append(pos, "x")
    var result = write_property_info(tree, indent=0)
    var expected = String("x\n{\n") * 11999 + 'x ""\n' + String("}\n") * 11999
    assert_equal(result, expected)
    for n in range(134):
        var text = String(String("z") * n, '"', String("x") * n, "🙂\n")
        var t = PropertyTree()
        _ = t.append(t.root(), text.copy(), text.copy())
        var scalar = write_property_info(t)
        var simd = write_property_info[64](t)
        assert_equal(simd, scalar)
        var again = read_property_info[16](simd)
        assert_equal(again.value(again.child(again.root(), 0)), text)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
