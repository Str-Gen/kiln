"""Compact survivors in place and invalidate only matching subtrees."""

from std.testing import (
    TestSuite,
    assert_true,
    assert_false,
    assert_equal,
    assert_raises,
)
from datastructures import PropertyTree, SlotKey, PropertyError, PropertyPath


def test_all_masks() raises:
    for mask in range(256):
        var t = PropertyTree()
        var parent = t.append(t.root(), "")
        var sibling = t.append(t.root(), "")
        var rows = List[SlotKey]()
        var leaves = List[SlotKey]()
        var expected = List[SlotKey]()
        for i in range(8):
            var hit = (mask >> i) & 1
            var id = t.append(
                parent, String() if hit else String("a.b"), String(i)
            )
            leaves.append(t.append(id, "", "z"))
            rows.append(id.copy())
            if not hit:
                expected.append(id.copy())
        assert_equal(t.erase_children(parent, ""), 8 - len(expected))
        assert_equal(t.erase_children(parent, ""), 0)
        assert_equal(t.child_count(parent), len(expected))
        assert_equal(len(t), 3 + len(expected) * 2)
        assert_true(t.contains(sibling))
        for i in range(8):
            var alive = not ((mask >> i) & 1)
            assert_equal(t.contains(rows[i]), alive)
            assert_equal(t.contains(leaves[i]), alive)
            if alive:
                assert_true(t.parent(leaves[i]).value() == rows[i])
                assert_true(t.parent(rows[i]).value() == parent)
        for i in range(len(expected)):
            assert_true(t.child(parent, i) == expected[i])
            assert_true(t.find(parent, "a.b", i).value() == expected[i])
        assert_equal(t.erase_children(parent, "a.b"), len(expected))
        assert_equal(len(t), 3)
        for _ in range(16):
            _ = t.append(parent, "")
        for id in rows:
            assert_false(t.contains(id))
        for id in leaves:
            assert_false(t.contains(id))


def test_index_rebuilds() raises:
    var t = PropertyTree()
    var r = t.root()
    var rows = List[SlotKey]()
    for i in range(128):
        rows.append(t.append(r, String(i % 4), String(i)))
    t.reverse_children(r)
    for k in [3, 0, 2, 1]:
        assert_equal(t.erase_children(r, String(k)), 32)
        assert_equal(t.erase_children(r, "missing"), 0)
        var counts = Dict[String, Int]()
        var pos = 0
        for i in range(127, -1, -1):
            if t.contains(rows[i]):
                var name = String(i % 4)
                var rank = counts.get(name, 0)
                assert_true(t.child(r, pos) == rows[i])
                assert_true(t.find(r, name, rank).value() == rows[i])
                if rank == 0:
                    assert_equal(t.get(PropertyPath(name)).value(), String(i))
                counts[name^] = rank + 1
                pos += 1
        assert_equal(t.child_count(r), pos)
    assert_equal(t.child_count(r), 0)


def test_iterative_and_invalid() raises:
    var t = PropertyTree()
    var r = t.root()
    var last = r.copy()
    for _ in range(30000):
        last = t.append(last, "gone")
    var saved = t.append(r, "stay")
    _ = t.append(saved, "gone")
    assert_equal(t.erase_children(r, "gone"), 1)
    assert_equal(len(t), 3)
    assert_false(t.contains(last))
    var foreign = t.copy()
    with assert_raises(error=PropertyError.invalid_node):
        _ = t.erase_children(last, "stay")
    with assert_raises(error=PropertyError.invalid_node):
        _ = t.erase_children(foreign.root(), "stay")
    assert_true(t.contains(saved))
    assert_equal(t.erase(saved), 2)
    assert_equal(len(t), 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
