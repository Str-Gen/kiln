from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import PropertyPath, PropertyTree


def test_paths_and_missing() raises:
    var tree = PropertyTree()
    var root = PropertyPath("")
    assert_equal(len(root), 0)
    assert_true(tree.resolve(root).value() == tree.root())
    assert_equal(tree.get(root).value(), "")
    _ = tree.put(root, "settings")
    var path = PropertyPath("service::e.u::端口", separator="::")
    assert_equal(len(path), 3)
    assert_true(not tree.get(path))
    var first = tree.put(path, "")
    var next = tree.add(path, "443")
    assert_true(first != next)
    assert_equal(tree.get(path).value(), "")
    assert_true(tree.resolve(path).value() == first)
    assert_true(tree.put(path, "80") == first)
    assert_equal(tree.value(next), "443")
    assert_equal(tree.get(root).value(), "settings")
    _ = tree.erase(first)
    assert_equal(tree.get(path).value(), "443")
    with assert_raises():
        _ = tree.add(root, "bad")
    for bad in [".", "a.", ".a", "a..b"]:
        with assert_raises():
            _ = PropertyPath(bad)
    with assert_raises():
        _ = PropertyPath("a", separator="")


def test_duplicate_ancestors_and_direct_lookup() raises:
    var tree = PropertyTree()
    var head = tree.append(tree.root(), "a")
    var other = tree.append(tree.root(), "a")
    _ = tree.append(other, "b", "2")
    var path = PropertyPath("a.b")
    assert_true(not tree.resolve(path))
    var new = tree.add(path, "1")
    assert_true(tree.parent(new).value() == head)
    assert_equal(tree.get(path).value(), "1")
    var text = String("root")
    for i in range(48):
        text.write("→", i)
    var long = PropertyPath(text, separator="→")
    var parts = StringSpan(text).split("→")
    assert_equal(len(long), len(parts))
    _ = tree.put(long, "deep")
    var pos = tree.root()
    for part in parts:
        pos = tree.find(pos, part).value().copy()
    assert_true(tree.resolve(long).value() == pos)


def test_deep_path() raises:
    var text = String("x")
    for _ in range(12000):
        text.write("/x")
    var path = PropertyPath(text, separator="/")
    var tree = PropertyTree()
    var pos = tree.put(path, "value")
    assert_true(tree.resolve(path).value() == pos)
    assert_equal(len(tree), 12002)


def test_indexed_siblings_preserve_first_match() raises:
    for count in [29, 30, 31, 32, 33, 65, 257]:
        var tree = PropertyTree()
        var root = tree.root()
        var path = PropertyPath("x")
        var first = tree.add(path, "old")
        for i in range(count):
            _ = tree.append(root, String(i), String(i))
        var other = tree.add(path, "late")
        assert_true(tree.resolve(path).value() == first)
        var front = tree.insert(root, 0, "x", "front")
        assert_true(tree.resolve(path).value() == front)
        assert_true(tree.find(root, "x", 1).value() == first)
        var copy = tree.copy()
        _ = tree.erase(front)
        assert_true(tree.put(path, "changed") == first)
        assert_equal(tree.value(other), "late")
        assert_equal(copy.get(path).value(), "front")
        _ = tree.erase(first)
        assert_true(tree.resolve(path).value() == other)
        for i in range(count):
            var node = tree.resolve(PropertyPath(String(i))).value().copy()
            _ = tree.erase(node)
            assert_true(tree.resolve(path).value() == other)
        assert_equal(len(tree), 2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
