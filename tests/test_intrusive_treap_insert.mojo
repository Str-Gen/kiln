"""Check upper-bound insertion, rotations, stable duplicates and lifetimes."""

from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_false, assert_raises

from datastructures import TreapNode, HookError, IntrusiveTreap
from intrusive_treap_model import check_treap
from lifetime_probe import LifetimeProbe


def _build(keys: List[Int], priorities: List[Int]) raises:
    var rows = List[TreapNode[Int, Int, Int]]()
    for i in range(len(keys)):
        rows.append(TreapNode(keys[i], priorities[i], i))
    var tree = IntrusiveTreap(Span(rows))
    var order = List[Int]()
    check_treap(tree, keys, priorities, order)
    for i in range(len(keys)):
        tree.insert(i)
        order.append(i)
        check_treap(tree, keys, priorities, order)
        with assert_raises(error=HookError.already_linked):
            tree.insert(i)
        assert_equal(len(tree), i + 1)
    _ = tree^
    for i in range(len(keys)):
        assert_false(rows[i].bound())
        assert_false(rows[i].linked())
        assert_equal(rows[i].value, i)


def test_all_short_key_and_priority_pairs() raises:
    for n in range(7):
        for code in range(4**n):
            var keys = List[Int]()
            var priorities = List[Int]()
            var rest = code
            for _ in range(n):
                keys.append(rest % 2)
                priorities.append(rest // 2 % 2)
                rest //= 4
            _build(keys, priorities)


def test_sorted_reversed_and_ties() raises:
    var keys = List[Int](length=255, fill_with=lambda i: i)
    _build(keys, keys)
    var reverse = keys.copy()
    reverse.reverse()
    _build(reverse, keys)
    _build(keys, reverse)
    var ties = List[Int](length=255, fill=0)
    _build(ties, reverse)
    _build(ties, ties)
    _build([Int.min, Int.max, 0, Int.min], [Int.max, -1, 0, Int.min])


def _descending(a: Int, b: Int) -> Bool:
    return a > b


def test_custom_order_and_errors() raises:
    var keys: List[Int] = [9, 2, 7, 9, 7, 9, 4]
    var priorities: List[Int] = [3, 5, 6, 6, 2, 1, -3]
    var rows = List[TreapNode[Int, Int, Int]]()
    for i in range(len(keys)):
        rows.append(TreapNode(keys[i], priorities[i], i))
    var tree = IntrusiveTreap[
        Int, Int, Int, origin_of(rows[0]), _descending, _descending
    ](Span(rows))
    var order = List[Int]()
    for i in [3, 5, 1, 4, 2, 0, 6]:
        tree.insert(i)
        order.append(i)
        check_treap(
            tree, keys, priorities, order, descending=True, max_heap=True
        )
    for bad in [-1, 7, Int.max]:
        with assert_raises(error=HookError.invalid_index):
            tree.insert(bad)
        check_treap(
            tree, keys, priorities, order, descending=True, max_heap=True
        )


def test_rotations_never_move_values() raises:
    var keys = List[Int](length=97, fill_with=lambda i: i % 11)
    var priorities = List[Int](length=97, fill_with=lambda i: (i * 13) % 17)
    var drops = ArcPointer(List[Int](length=97, fill=0))
    var moves = ArcPointer(0)
    var rows = List[TreapNode[Int, Int, LifetimeProbe]]()
    for i in range(97):
        rows.append(
            TreapNode(keys[i], priorities[i], LifetimeProbe(i, drops, moves))
        )
    var addresses = List[Int]()
    for i in range(97):
        addresses.append(Int(Pointer(to=rows[i].value)))
    var before = moves[]
    var tree = IntrusiveTreap(Span(rows))
    var order = List[Int]()
    for i in range(97):
        var slot = (i * 43) % 97
        tree.insert(slot)
        order.append(slot)
        check_treap(tree, keys, priorities, order)
        for j in range(97):
            assert_equal(Int(Pointer(to=tree.value(j))), addresses[j])
            assert_equal(tree.value(j).id, j)
            assert_equal(drops[][j], 0)
    _ = tree^
    assert_equal(moves[], before)
    rows.clear()
    assert_equal(drops[], List[Int](length=97, fill=1))


def test_equal_priority_uses_existing_parent() raises:
    var rows = [TreapNode(5, 1, 0), TreapNode(2, 1, 1), TreapNode(7, 1, 2)]
    var tree = IntrusiveTreap(Span(rows))
    for i in [1, 2, 0]:
        tree.insert(i)
        assert_equal(tree.root().value(), 1)
    var moved = tree^
    assert_equal(len(moved), 3)
    assert_equal(moved.root().value(), 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
