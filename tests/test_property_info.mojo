"""Model INFO order, duplicate names, depth and input errors."""
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import (
    read_property_info,
    INFOError,
    PropertyKind,
    PropertyPath,
)


def test_order_and_ownership() raises:
    var source = String(
        'site prod a.b "two; words"\r\n; comment\n{\n',
        (
            '"" child bare\n nested "first" \\ ; a\n\n ; b\n " + last" { inner'
            " }\n}\n"
        ),
        'site "" { } site tail',
    )
    var tree = read_property_info[16](source)
    source.resize(0)
    var root = tree.root()
    assert_equal(len(tree), 9)
    assert_equal(tree.child_count(root), 4)
    var names: List[String] = ["site", "a.b", "site", "site"]
    var values: List[String] = ["prod", "two; words", "", "tail"]
    for i in range(len(names)):
        var at = tree.child(root, i)
        assert_equal(tree.key(at), names[i])
        assert_equal(tree.value(at), values[i])
        assert_equal(tree.kind(at), PropertyKind.automatic)
    var branch = tree.child(root, 1)
    assert_equal(tree.child_count(branch), 3)
    assert_equal(tree.key(tree.child(branch, 0)), "")
    assert_equal(tree.value(tree.child(branch, 0)), "child")
    assert_equal(tree.key(tree.child(branch, 1)), "bare")
    var nest = tree.child(branch, 2)
    assert_equal(tree.value(nest), "first + last")
    assert_equal(tree.key(tree.child(nest, 0)), "inner")
    assert_true(tree.find(root, "site", 2).value() == tree.child(root, 3))
    assert_equal(tree.get(PropertyPath("site")).value(), "prod")
    assert_true(not tree.get(PropertyPath("a.b")))


def _error(
    s: StringSpan,
    expected: INFOError,
    bytes: Int = 100,
    nodes: Int = 10,
    depth: Int = 10,
) raises:
    var caught = False
    try:
        _ = read_property_info(
            s, max_bytes=bytes, max_nodes=nodes, max_depth=depth
        )
    except e:
        caught = True
        assert_equal(e, expected)
    assert_true(caught)


def test_errors_and_limits() raises:
    _error("}", INFOError.unexpected_close(0))
    _error("a {}  {", INFOError.unexpected_open(6))
    _error("a { b { }", INFOError.missing_close(9))
    _error("a { b { } } }", INFOError.unexpected_close(12))
    _error('"a" \\', INFOError.key_continuation(4))
    _error('a "x" \\\n b', INFOError.expected_fragment(9))
    _error('a "x" \\', INFOError.expected_fragment(7))
    _error("a bad\\q", INFOError.bad_escape(5))
    _error("a\\", INFOError.bad_escape(1))
    _error("α", INFOError.byte_limit(1), 1)
    _error("α {b c }", INFOError.depth_limit(4), 9, 1, 1)
    _error("α {b c }", INFOError.node_limit(4), 9, 1, 2)
    _error("", INFOError.invalid_limit(), -1)
    _error("", INFOError.invalid_limit(), 0, -1)
    _error("", INFOError.invalid_limit(), 0, 0, -1)
    assert_equal(
        len(read_property_info("", max_bytes=0, max_nodes=0, max_depth=0)), 1
    )
    assert_equal(len(read_property_info("\n;\n  ;ok")), 1)
    assert_equal(
        len(
            read_property_info(
                "α {b c }", max_bytes=9, max_nodes=2, max_depth=2
            )
        ),
        3,
    )


def _wide[width: Int]() raises:
    var s = String("group { ")
    var counts = Dict[String, Int]()
    for i in range(1025):
        var key = String("k", i % 47)
        s.write(key, " ", i, " ")
        counts[key] = counts.get(key, 0) + 1
    s.write("}")
    var tree = read_property_info[width](s)
    var group = tree.child(tree.root(), 0)
    assert_equal(tree.child_count(group), 1025)
    for i in range(1025):
        var at = tree.child(group, i)
        assert_equal(tree.key(at), String("k", i % 47))
        assert_equal(tree.value(at), String(i))
        assert_true(tree.parent(at).value() == group)
    for item in counts.items():
        var last = tree.find(group, item.key, item.value - 1).value().copy()
        assert_equal(tree.key(last), item.key)
        assert_true(not tree.find(group, item.key, item.value))


def test_wide_siblings() raises:
    comptime for p in range(7):
        _wide[1 << p]()


def test_deep_stack_free() raises:
    var n = 12000
    var document = String("x {") * n + String("}") * n
    var tree = read_property_info[32](document, max_depth=n)
    assert_equal(len(tree), n + 1)
    var parent = tree.root()
    for _ in range(n):
        parent = tree.child(parent, 0)
        assert_equal(tree.key(parent), "x")
    assert_equal(tree.child_count(parent), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
