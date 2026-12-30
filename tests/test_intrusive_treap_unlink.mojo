"""Check successor identity, deletion balance, reuse and destruction."""

from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_false, assert_raises

from datastructures import TreapNode, HookError, IntrusiveTreap
from intrusive_treap_model import check_treap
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


def _exhaust(keys: List[Int], priorities: List[Int]) raises:
    var rows = List[TreapNode[Int, Int, Int]]()
    for i in range(5):
        rows.append(TreapNode(keys[i], priorities[i], i))
    var tree = IntrusiveTreap(Span(rows))
    for a in range(120):
        var arrival = _permutation(a)
        for b in range(120):
            var order = List[Int]()
            for i in arrival:
                tree.insert(i)
                order.append(i)
                check_treap(tree, keys, priorities, order)
            for i in _permutation(b):
                assert_equal(tree.unlink(i), _remove(order, keys, i))
                check_treap(tree, keys, priorities, order)
                assert_equal(tree.value(i), i)
            assert_equal(len(tree), 0)


def test_all_five_slot_insert_erase_orders() raises:
    var cases: List[List[Int]] = [
        [0, 1, 2, 3, 4],
        [1, 1, 1, 1, 1],
        [4, 1, 3, 1, 2],
    ]
    for priorities in cases:
        _exhaust([0, 1, 2, 3, 4], priorities)
        _exhaust([1, 2, 1, 1, 2], priorities)


def test_tied_children_promote_right() raises:
    var rows = [TreapNode(1, 0, 0), TreapNode(0, 1, 1), TreapNode(2, 1, 2)]
    var tree = IntrusiveTreap(Span(rows))
    for i in range(3):
        tree.insert(i)
    assert_equal(tree.unlink(0).value(), 2)
    assert_equal(tree.root().value(), 2)
    assert_equal(tree.nth(0).value(), 1)
    assert_equal(tree.rank(2), 1)


def test_long_chain_without_recursion() raises:
    comptime n = 12000
    var rows = List[TreapNode[Int, Int, Int]](capacity=n)
    for i in range(n):
        rows.append(TreapNode(i, -i, i))
    var tree = IntrusiveTreap(Span(rows))
    for i in range(n):
        tree.insert(i)
    assert_equal(tree.rank(0), 0)
    assert_equal(tree.nth(0).value(), 0)
    assert_equal(tree.unlink(0).value(), 1)
    assert_equal(tree.unlink(n // 2).value(), n // 2 + 1)
    assert_equal(tree.rank(n - 1), n - 3)
    tree.clear()
    for i in range(n):
        assert_false(tree.linked(i))
        assert_equal(tree.value(i), i)


def test_repeated_toggles_and_root_deletions() raises:
    comptime n = 127
    var priorities = List[Int](length=n, fill_with=lambda i: (i * 43) % 23)
    var keys = List[Int](length=n, fill_with=lambda i: (i * 73) % 17)
    var rows = List[TreapNode[Int, Int, Int]]()
    for i in range(n):
        rows.append(TreapNode(keys[i], priorities[i], i))
    var tree = IntrusiveTreap(Span(rows))
    var order = List[Int]()
    var state = UInt32(20261230)
    for step in range(4096):
        state = state * 1664525 + 1013904223
        var i = Int(state >> 8) % n
        if len(tree) and step % 11 == 0:
            i = tree.root().value()
        if i in order:
            assert_equal(tree.unlink(i), _remove(order, keys, i))
        else:
            tree.insert(i)
            order.append(i)
        check_treap(tree, keys, priorities, order)
    while len(tree):
        var root = tree.root().value()
        assert_equal(tree.unlink(root), _remove(order, keys, root))
        check_treap(tree, keys, priorities, order)


def test_failures_and_unlink_last() raises:
    var rows = [TreapNode(2, 5, 0), TreapNode(2, -1, 1), TreapNode(1, 3, 2)]
    var tree = IntrusiveTreap(Span(rows))
    tree.clear()
    with assert_raises(error=HookError.wrong_owner):
        _ = tree.unlink(0)
    tree.insert(1)
    for i in [-1, 3, Int.max]:
        with assert_raises(error=HookError.invalid_index):
            _ = tree.unlink(i)
    with assert_raises(error=HookError.wrong_owner):
        _ = tree.unlink(0)
    check_treap(tree, [2, 2, 1], [5, -1, 3], [1])
    assert_false(tree.unlink(1))
    with assert_raises(error=HookError.wrong_owner):
        _ = tree.unlink(1)
    assert_false(tree.root())


def test_unlink_and_clear_preserve_payloads() raises:
    var keys = List[Int](length=65, fill_with=lambda i: i % 7)
    var priorities = List[Int](length=65, fill_with=lambda i: i % 13)
    var drops = ArcPointer(List[Int](length=65, fill=0))
    var moves = ArcPointer(0)
    var rows = List[TreapNode[Int, Int, LifetimeProbe]]()
    for i in range(65):
        rows.append(
            TreapNode(keys[i], priorities[i], LifetimeProbe(i, drops, moves))
        )
    var addresses = List[Int]()
    for i in range(65):
        addresses.append(Int(Pointer(to=rows[i].value)))
    var before = moves[]
    var tree = IntrusiveTreap(Span(rows))
    for count in range(66):
        var order = List[Int]()
        for i in range(count):
            tree.insert(i)
            order.append(i)
        for i in range(0, count, 3):
            assert_equal(tree.unlink(i), _remove(order, keys, i))
            check_treap(tree, keys, priorities, order)
            for j in range(len(keys)):
                assert_equal(Int(Pointer(to=tree.value(j))), addresses[j])
                assert_equal(drops[][j], 0)
            assert_equal(moves[], before)
            tree.insert(i)
            order.append(i)
        check_treap(tree, keys, priorities, order)
        tree.clear()
        check_treap(tree, keys, priorities, [])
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
