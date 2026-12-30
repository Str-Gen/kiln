"""Check successor identity, deletion balance, reuse and destruction."""

from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_false, assert_raises

from datastructures import AVLNode, HookError, IntrusiveAVL
from intrusive_avl_model import check_avl
from lifetime_probe import LifetimeProbe


def _permutation(index: Int) -> List[Int]:
    var remaining: List[Int] = [0, 1, 2, 3, 4]
    var order = List[Int]()
    var code = index
    for radix in range(5, 0, -1):
        order.append(remaining.pop(code % radix))
        code //= radix
    return order^


def _remove(
    mut order: List[Int], keys: List[Int], target: Int
) -> Optional[Int]:
    var pos = 0
    while order[pos] != target:
        pos += 1
    _ = order.pop(pos)
    var successor = Optional[Int]()
    for i in range(len(order)):
        var slot = order[i]
        if keys[slot] == keys[target] and i >= pos:
            return slot
        if keys[slot] > keys[target] and (
            not successor or keys[slot] < keys[successor.value()]
        ):
            successor = slot
    return successor


def _exhaust(keys: List[Int]) raises:
    var rows = List[AVLNode[Int, Int]]()
    for i in range(5):
        rows.append(AVLNode(keys[i], i))
    var tree = IntrusiveAVL(Span(rows))
    for a in range(120):
        var arrival = _permutation(a)
        for b in range(120):
            var order = List[Int]()
            for i in arrival:
                tree.insert(i)
                order.append(i)
                check_avl(tree, keys, order)
            for i in _permutation(b):
                assert_equal(tree.unlink(i), _remove(order, keys, i))
                check_avl(tree, keys, order)
                assert_equal(tree.value(i), i)
            assert_equal(len(tree), 0)


def test_all_five_slot_insert_erase_orders() raises:
    _exhaust([0, 1, 2, 3, 4])
    _exhaust([1, 2, 1, 1, 2])


def test_successor_transplant_preserves_subtree_height() raises:
    # Removing slot 0 promotes slot 5. Its old parent still has a right
    # leaf, so the first repair step sees no height change.
    var keys: List[Int] = [4, 2, 6, 1, 3, 5, 7]
    var rows = List[AVLNode[Int, Int]]()
    var order = List[Int]()
    for i in range(len(keys)):
        rows.append(AVLNode(keys[i], i))
    var tree = IntrusiveAVL(Span(rows))
    for i in range(len(keys)):
        tree.insert(i)
        order.append(i)
    assert_equal(tree.unlink(0), _remove(order, keys, 0))
    check_avl(tree, keys, order)
    assert_equal(tree.height(), 3)


def test_repeated_toggles_and_root_deletions() raises:
    comptime n = 127
    var keys = List[Int](length=n, fill_with=lambda i: (i * 73) % 17)
    var rows = List[AVLNode[Int, Int]]()
    for i in range(n):
        rows.append(AVLNode(keys[i], i))
    var tree = IntrusiveAVL(Span(rows))
    var order = List[Int]()
    var state = UInt32(20261230)
    for step in range(4096):
        state = state * 1664525 + 1013904223
        var i = Int(state >> 8) % n
        if len(tree) and step % 11 == 0:
            i = tree._tree.root
        if i in order:
            assert_equal(tree.unlink(i), _remove(order, keys, i))
        else:
            tree.insert(i)
            order.append(i)
        check_avl(tree, keys, order)
    while len(tree):
        var root = tree._tree.root
        assert_equal(tree.unlink(root), _remove(order, keys, root))
        check_avl(tree, keys, order)


def test_failures_and_unlink_last() raises:
    var rows = [AVLNode(2, 0), AVLNode(2, 1), AVLNode(1, 2)]
    var tree = IntrusiveAVL(Span(rows))
    tree.clear()
    with assert_raises(error=HookError.wrong_owner):
        _ = tree.unlink(0)
    tree.insert(1)
    for i in [-1, 3, Int.max]:
        with assert_raises(error=HookError.invalid_index):
            _ = tree.unlink(i)
    with assert_raises(error=HookError.wrong_owner):
        _ = tree.unlink(0)
    check_avl(tree, [2, 2, 1], [1])
    assert_false(tree.unlink(1))
    with assert_raises(error=HookError.wrong_owner):
        _ = tree.unlink(1)
    assert_equal(tree.height(), 0)


def test_unlink_and_clear_preserve_payloads() raises:
    var keys = List[Int](length=65, fill_with=lambda i: i % 7)
    var drops = ArcPointer(List[Int](length=65, fill=0))
    var moves = ArcPointer(0)
    var rows = List[AVLNode[Int, LifetimeProbe]]()
    for i in range(65):
        rows.append(AVLNode(keys[i], LifetimeProbe(i, drops, moves)))
    var addresses = List[Int]()
    for i in range(65):
        addresses.append(Int(Pointer(to=rows[i].value)))
    var before = moves[]
    var tree = IntrusiveAVL(Span(rows))
    for count in range(66):
        var order = List[Int]()
        for i in range(count):
            tree.insert(i)
            order.append(i)
        for i in range(0, count, 3):
            assert_equal(tree.unlink(i), _remove(order, keys, i))
            assert_equal(drops[][i], 0)
            assert_equal(moves[], before)
            tree.insert(i)
            order.append(i)
        check_avl(tree, keys, order)
        tree.clear()
        check_avl(tree, keys, [])
        for i in range(65):
            assert_equal(Int(Pointer(to=tree.value(i))), addresses[i])
            assert_equal(tree.value(i).id, i)
            assert_equal(drops[][i], 0)
    _ = tree^
    assert_equal(moves[], before)
    rows.clear()
    assert_equal(drops[], List[Int](length=65, fill=1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
