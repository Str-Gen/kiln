from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    PropertyTree,
    PropertyKind,
    PropertyPath,
    read_property_ini,
    write_property_ini,
    parse_ini,
    INIError,
)


def test_sections_order_values_and_limits() raises:
    var source = String(
        " # header\r\nz= 1=2 \ra= \n[empty]\n[β]\n port = 80\nhost=#literal\n"
    )
    var tree = read_property_ini(source)
    var expected = String("z=1=2\na=\n[empty]\n[β]\nport=80\nhost=#literal\n")
    assert_equal(
        write_property_ini(tree, max_bytes=expected.byte_length()), expected
    )
    with assert_raises():
        _ = write_property_ini(tree, max_bytes=expected.byte_length() - 1)
    assert_equal(tree.get(PropertyPath("β.host")).value(), "#literal")
    assert_equal(tree.kind(tree.child(tree.root(), 2)), PropertyKind.object)
    _ = tree.put(PropertyPath("empty.name"), "entry")
    assert_equal(parse_ini(write_property_ini(tree))["empty"]["name"], "entry")
    assert_equal(write_property_ini(read_property_ini("")), "")
    with assert_raises():
        _ = read_property_ini("x=2", max_line=2)
    with assert_raises():
        _ = read_property_ini("[a]", max_sections=0)
    with assert_raises():
        _ = read_property_ini("x=2", max_entries=0)
    with assert_raises():
        _ = read_property_ini("x=2", max_bytes=2)
    var caught = False
    try:
        _ = read_property_ini("x=2\nx=3\n")
    except e:
        assert_equal(e, INIError.duplicate_key(2))
        caught = True
    assert_true(caught)


def test_invalid_shapes() raises:
    for key in ["", "[key]", "a=b", "#k", ";k", " k", "k\t", "a\nb", "a\rb"]:
        var tree = PropertyTree()
        _ = tree.append(tree.root(), key, "value")
        with assert_raises():
            _ = write_property_ini(tree)
    for value in [" x", "x ", "\tab", "x\ty\t", "a\nb", "a\rb"]:
        var tree = PropertyTree()
        _ = tree.append(tree.root(), "k", value)
        with assert_raises():
            _ = write_property_ini(tree)
    for fault in range(9):
        var tree = PropertyTree()
        var section = tree.append(
            tree.root(), "section", kind=PropertyKind.object
        )
        var child = tree.append(section, "item", "ok")
        match fault:
            case 0:
                tree.set_value(tree.root(), "forbidden")
            case 1:
                _ = tree.append(
                    tree.root(), "section", kind=PropertyKind.object
                )
            case 2:
                _ = tree.append(section, "item")
            case 3:
                _ = tree.append(child, "tooDeep")
            case 4:
                tree.set_value(section, "value")
            case 5:
                _ = tree.append(tree.root(), "after", "late")
            case 6:
                _ = tree.append(tree.root(), "bad]", kind=PropertyKind.object)
            case 7:
                tree.set_kind(child, PropertyKind.array)
            case _:
                tree.set_kind(tree.root(), PropertyKind.text)
        with assert_raises():
            _ = write_property_ini(tree)


def test_generated_round_trips() raises:
    for count in range(18):
        var text = String("global = value\n")
        for i in range(count):
            text.write("[section-", i, "]\n")
            for j in range((3 * i + 1) % 7):
                text.write("k-", j, " = ", i, " ; # ", j, "\n")
        var expected = parse_ini(text)
        var canonical = write_property_ini(read_property_ini(text))
        var actual = parse_ini(canonical)
        assert_equal(len(actual), len(expected))
        for section in expected:
            assert_true(section in actual)
            assert_equal(len(actual[section]), len(expected[section]))
            for k in expected[section]:
                assert_equal(actual[section][k], expected[section][k])
        assert_equal(
            write_property_ini(read_property_ini(canonical)), canonical
        )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
