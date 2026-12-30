"""Position disjointness and iteration order through detached subtree copies."""

from std.testing import (
    TestSuite,
    assert_true,
    assert_false,
    assert_equal,
    assert_raises,
)
from datastructures import PropertyTree, PropertyKind, PropertyError, SlotKey


def _check(t: PropertyTree, selected: SlotKey, fresh: PropertyTree) raises:
    var pair = List[Tuple[SlotKey, SlotKey]]()
    var root = fresh.root()
    assert_false(fresh.parent(root))
    assert_equal(fresh.key(root), "")
    pair.append((selected.copy(), root.copy()))
    var visited = 0
    while pair:
        var (a, b) = pair.pop()
        assert_false(t.contains(b))
        assert_false(fresh.contains(a))
        assert_equal(t.value(a), fresh.value(b))
        assert_equal(t.kind(a), fresh.kind(b))
        assert_equal(t.child_count(a), fresh.child_count(b))
        var counts = Dict[String, Int]()
        for i in range(t.child_count(a)):
            var x = t.child(a, i)
            var y = fresh.child(b, i)
            var k = t.key(x)
            assert_equal(fresh.key(y), k)
            assert_true(fresh.parent(y).value() == b)
            var rank = counts.get(k, 0)
            assert_true(fresh.find(b, k, rank).value() == y)
            counts[k^] = rank + 1
            pair.append((x^, y^))
        visited += 1
    assert_equal(visited, len(fresh))


def test_root_wide_rows_and_holes() raises:
    var t = PropertyTree("root", kind=PropertyKind.object)
    var r = t.root()
    var section = t.append(r, "part", "data", kind=PropertyKind.array)
    var other = t.append(r, "part", "untouched")
    var saved = List[SlotKey]()
    for i in range(90):
        var c = t.append(section, String(i % 7), String(i))
        _ = t.append(c, "", "", kind=PropertyKind.object)
        saved.append(c^)
    for i in range(0, 90, 3):
        _ = t.erase(saved[i])
    for i in range(8):
        _ = t.append(section, "λ", String(i), kind=PropertyKind.text)
    t.reverse_children(section)
    var copy = t.clone_subtree(section)
    _check(t, section, copy)
    _check(t, r, t.clone_subtree(r))
    _check(t, r, t.copy())
    _check(t, other, t.clone_subtree(other))
    var croot = copy.root()
    copy.set_value(croot, "changed")
    assert_equal(copy.erase_children(croot, "λ"), 8)
    assert_equal(t.value(section), "data")
    assert_equal(t.child_count(section), 68)
    assert_equal(t.erase(section), 129)
    assert_true(t.contains(other))
    _ = t^
    assert_equal(copy.child_count(croot), 60)
    assert_equal(copy.value(croot), "changed")
    assert_equal(copy.kind(croot), PropertyKind.array)


def test_deterministic_nested_subsets() raises:
    var t = PropertyTree()
    var rows = List[SlotKey]()
    rows.append(t.root())
    var state = UInt32(1234)
    for i in range(511):
        state = state * 1664525 + 1013904223
        var k = Int(state >> 8) % len(rows)
        rows.append(t.append(rows[k], String(i % 3), String(i)))
    for r in rows:
        _check(t, r, t.clone_subtree(r))


def test_deep_and_invalid() raises:
    var t = PropertyTree()
    var r = t.root()
    var mid = t.append(r, "p", "start")
    var current = mid.copy()
    for _ in range(30000):
        current = t.append(current, "")
    var copy = t.clone_subtree(mid)
    assert_equal(len(copy), 30001)
    assert_false(copy.contains(current))
    assert_equal(t.erase(mid), 30001)
    with assert_raises(error=PropertyError.invalid_node):
        _ = t.clone_subtree(current)
    with assert_raises(error=PropertyError.invalid_node):
        _ = t.clone_subtree(copy.root())
    assert_equal(len(t), 1)
    assert_equal(copy.erase_children(copy.root(), ""), 1)
    assert_equal(copy.value(copy.root()), "start")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
