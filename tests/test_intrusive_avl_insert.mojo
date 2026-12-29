"""Check upper-bound insertion, rotations, stable duplicates and lifetimes."""

from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_false, assert_raises

from datastructures import AVLNode, HookError, IntrusiveAVL
from intrusive_avl_model import check_avl
from lifetime_probe import LifetimeProbe


def _build(keys: List[Int]) raises:
    var rows = List[AVLNode[Int, Int]]()
    for i in range(len(keys)):
        rows.append(AVLNode(keys[i], i))
    var tree = IntrusiveAVL(Span(rows))
    var order = List[Int]()
    check_avl(tree, keys, order)
    for i in range(len(keys)):
        tree.insert(i)
        order.append(i)
        check_avl(tree, keys, order)
        with assert_raises(error=HookError.already_linked):
            tree.insert(i)
        assert_equal(len(tree), i + 1)
    _ = tree^
    for i in range(len(keys)):
        assert_false(rows[i].bound())
        assert_false(rows[i].linked())
        assert_equal(rows[i].value, i)


def test_all_short_ternary_orders() raises:
    for n in range(7):
        for code in range(3**n):
            var keys = List[Int]()
            var rest = code
            for _ in range(n):
                keys.append(rest % 3)
                rest //= 3
            _build(keys)


def test_sorted_reversed_and_ties() raises:
    var keys = List[Int](length=255, fill_with=lambda i: i)
    _build(keys)
    keys.reverse()
    _build(keys)
    _build(List[Int](length=255, fill=0))
    _build([Int.min, Int.max, 0, Int.min, -1, 0, 0, Int.max])


def _descending(a: Int, b: Int) -> Bool:
    return a > b


def test_custom_order_and_errors() raises:
    var keys: List[Int] = [9, 2, 7, 9, 7, 9, 4]
    var rows = List[AVLNode[Int, Int]]()
    for i in range(len(keys)):
        rows.append(AVLNode(keys[i], i))
    var tree = IntrusiveAVL[Int, Int, origin_of(rows[0]), _descending](
        Span(rows)
    )
    var order = List[Int]()
    for i in [3, 5, 1, 4, 2, 0, 6]:
        with assert_raises(error=HookError.wrong_owner):
            _ = tree.after(i)
        with assert_raises(error=HookError.wrong_owner):
            _ = tree.before(i)
        tree.insert(i)
        order.append(i)
        check_avl(tree, keys, order, descending=True)
    for bad in [-1, 7, Int.max]:
        with assert_raises(error=HookError.invalid_index):
            tree.insert(bad)
        with assert_raises(error=HookError.invalid_index):
            _ = tree.after(bad)
        with assert_raises(error=HookError.invalid_index):
            _ = tree.before(bad)
        check_avl(tree, keys, order, descending=True)


def test_rotations_never_move_values() raises:
    var keys = List[Int](length=97, fill_with=lambda i: i % 11)
    var drops = ArcPointer(List[Int](length=97, fill=0))
    var moves = ArcPointer(0)
    var rows = List[AVLNode[Int, LifetimeProbe]]()
    for i in range(97):
        rows.append(AVLNode(keys[i], LifetimeProbe(i, drops, moves)))
    var addresses = List[Int]()
    for i in range(97):
        addresses.append(Int(Pointer(to=rows[i].value)))
    var before = moves[]
    var tree = IntrusiveAVL(Span(rows))
    var order = List[Int]()
    for i in range(97):
        var slot = (i * 43) % 97
        tree.insert(slot)
        order.append(slot)
        check_avl(tree, keys, order)
        for j in range(97):
            assert_equal(Int(Pointer(to=tree.value(j))), addresses[j])
            assert_equal(tree.value(j).id, j)
            assert_equal(drops[][j], 0)
    _ = tree^
    assert_equal(moves[], before)
    rows.clear()
    assert_equal(drops[], List[Int](length=97, fill=1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
