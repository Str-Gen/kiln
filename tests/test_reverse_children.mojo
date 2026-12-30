"""Preserve repeated names, all descendants and first-match lookups."""

from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import (
    PropertyTree,
    PropertyPath,
    PropertyError,
    PropertyKind,
    SlotKey,
)


def test_reversal_boundaries() raises:
    for n in [0, 1, 2, 3, 7, 31, 32, 33, 64, 129, 257]:
        var tree = PropertyTree()
        var root = tree.root()
        var before = tree.append(root, "left")
        var parent = tree.append(root, "p", "value", kind=PropertyKind.object)
        var after = tree.append(root, "right")
        var ids = List[SlotKey]()
        var names = List[String]()
        var keys: List[String] = ["", "k", "a.b", "λ", "k", "a\0b"]
        for i in range(n):
            var name = keys[i % 6].copy()
            var id = tree.append(parent, name.copy(), String(i))
            ids.append(id.copy())
            names.append(name^)
            for tag in ["a", "b"]:
                _ = tree.append(
                    id, tag.copy(), String(i), kind=PropertyKind.text
                )
        for turn in range(2):
            tree.reverse_children(parent)
            ids.reverse()
            names.reverse()
            assert_equal(len(tree), 4 + 3 * n)
            assert_true(tree.child(root, 0) == before)
            assert_true(tree.child(root, 2) == after)
            assert_equal(tree.kind(parent), PropertyKind.object)
            assert_equal(tree.value(parent), "value")
            var offsets = Dict[String, Int]()
            for i in range(n):
                ref id = ids[i]
                var serial = n - 1 - i if turn == 0 else i
                assert_true(tree.child(parent, i) == id)
                assert_true(tree.parent(id).value() == parent)
                assert_equal(tree.key(id), names[i])
                assert_equal(tree.value(id), String(serial))
                var rank = offsets.get(names[i], 0)
                assert_true(tree.find(parent, names[i], rank).value() == id)
                offsets[names[i].copy()] = rank + 1
                assert_equal(tree.key(tree.child(id, 0)), "a")
                assert_equal(tree.key(tree.child(id, 1)), "b")
                assert_equal(tree.kind(tree.child(id, 1)), PropertyKind.text)
            for k in keys:
                assert_true(not tree.find(parent, k, offsets.get(k, 0)))


def test_path_and_edits() raises:
    var t = PropertyTree()
    var r = t.root()
    for i in range(32):
        _ = t.append(r, "x", String(i))
    var path = PropertyPath("x")
    t.reverse_children(r)
    assert_equal(t.get(path).value(), "31")
    var first = t.put(path, "changed")
    assert_true(t.child(r, 0) == first)
    assert_equal(t.erase(first), 1)
    assert_equal(t.get(path).value(), "30")
    t.reverse_children(r)
    assert_equal(t.get(path).value(), "0")
    _ = t.insert(r, 0, "x", "new")
    t.reverse_children(r)
    assert_equal(t.get(path).value(), "30")
    assert_equal(t.value(t.child(r, 31)), "new")


def test_invalid_parent() raises:
    var t = PropertyTree()
    var r = t.root()
    var stale = t.append(r, "x")
    _ = t.erase(stale)
    var live = t.append(r, "y")
    var other = t.copy()
    with assert_raises(error=PropertyError.invalid_node):
        t.reverse_children(stale)
    with assert_raises(error=PropertyError.invalid_node):
        t.reverse_children(other.root())
    assert_true(t.child(r, 0) == live)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
