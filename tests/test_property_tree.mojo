from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import PropertyTree, PropertyKind, PropertyError, SlotKey


def test_handles_duplicates_and_edits() raises:
    var tree = PropertyTree("root")
    var root = tree.root()
    assert_equal(len(tree), 1)
    assert_true(not tree.parent(root))
    var a = tree.append(root, "x", "a")
    var c = tree.append(root, "x", "c")
    var b = tree.insert(root, 1, "y", "b")
    var leaf = tree.append(b, "z", "", kind=PropertyKind.text)
    assert_true(tree.parent(leaf).value() == b)
    assert_true(tree.find(root, "x").value() == a)
    assert_true(tree.find(root, "x", 1).value() == c)
    assert_true(not tree.find(root, "x", 2))
    assert_true(tree.child(root, 2) == c)
    assert_equal(tree.kind(leaf), PropertyKind.text)
    var copy = tree.copy()
    assert_true(not copy.contains(root))
    var other = copy.child(copy.root(), 1)
    assert_equal(copy.value(other), "b")
    with assert_raises():
        _ = tree.erase(other)
    with assert_raises():
        _ = tree.value(other)
    assert_equal(tree.erase(b), 2)
    assert_true(not tree.contains(b))
    assert_true(not tree.contains(leaf))
    assert_true(tree.child(root, 1) == c)
    assert_equal(tree.child_count(root), 2)
    var next = tree.append(a, "y", "d")
    assert_true(next != leaf and next != b)
    with assert_raises():
        tree.set_value(leaf, "stale")
    with assert_raises():
        _ = tree.erase(root)
    with assert_raises():
        _ = tree.insert(root, -1, "bad")
    with assert_raises():
        _ = tree.child(root, 2)
    with assert_raises():
        _ = tree.find(root, "x", -1)
    assert_equal(len(tree), 4)
    tree.set_value(a, "edited")
    tree.set_kind(a, PropertyKind.object)
    assert_equal(copy.value(copy.child(copy.root(), 0)), "a")
    assert_equal(copy.kind(copy.child(copy.root(), 0)), PropertyKind.automatic)
    var moved = tree^
    assert_true(moved.contains(next))
    assert_equal(moved.value(a), "edited")


def test_ordered_list_model() raises:
    var tree = PropertyTree()
    var root = tree.root()
    var model = List[Tuple[String, String]]()
    var ids = List[SlotKey]()
    for i in range(1200):
        var n = len(model)
        if n and (i * 37 + 11) % 11 < 4:
            var j = (i * 17 + 2) % n
            var stale = ids.pop(j)
            _ = model.pop(j)
            assert_equal(tree.erase(stale), 1)
            assert_true(not tree.contains(stale))
        else:
            var j = (i * 73 + 1) % (n + 1)
            var key = String(i % 31)
            var value = String(i * i)
            model.insert(j, (key.copy(), value.copy()))
            ids.insert(j, tree.insert(root, j, key, value))
        assert_equal(len(tree), len(model) + 1)
        if i % 19 == 0:
            var seen = Dict[String, Int]()
            for j in range(len(model)):
                var key = model[j][0].copy()
                var at = tree.child(root, j)
                assert_true(at == ids[j])
                assert_equal(tree.key(at), key)
                assert_equal(tree.value(at), model[j][1])
                var count = seen.get(key, 0)
                assert_true(tree.find(root, key, count).value() == at)
                seen[key^] = count + 1
            for key in seen:
                assert_true(not tree.find(root, key, seen[key]))


def test_deep_copy_and_destruction() raises:
    var tree = PropertyTree()
    var node = tree.root()
    for _ in range(20000):
        node = tree.append(node, "k")
    var copy = tree.copy()
    assert_equal(tree.erase(tree.child(tree.root(), 0)), 20000)
    assert_equal(len(tree), 1)
    assert_true(not tree.contains(node))
    assert_equal(len(copy), 20001)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
