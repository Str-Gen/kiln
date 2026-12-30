"""Reverse only the selected hook, including subspans and detached nodes."""
from std.testing import TestSuite, assert_equal, assert_false, assert_raises
from datastructures import HookError, IntrusiveLists, ListNode
from list_hook_model import check_links


@fieldwise_init
struct Item(Movable):
    var id: Int


def test_reversal_and_identity() raises:
    for n in range(130):
        var rows = List[ListNode[Item, 2]]()
        for i in range(n + 2):
            rows.append(ListNode[Item, 2](Item(i)))
        var view = IntrusiveLists(Span(rows)[1 : n + 1], 2)
        var a = List[Int]()
        var b = List[Int]()
        var other = List[Int]()
        for i in range(n):
            view.push_front[1](0, i)
            other.insert(0, i)
            if i % 3 == 0:
                view.push_front(1, i)
                b.insert(0, i)
            elif i % 3 == 1:
                view.push_back(0, i)
                a.append(i)
        for _ in range(3):
            view.reverse(0)
            a.reverse()
            check_links[0](view, 0, a)
            check_links[0](view, 1, b)
            check_links[1](view, 0, other)
            view.reverse[1](0)
            other.reverse()
            check_links[1](view, 0, other)
            for i in range(n):
                assert_equal(view.value(i).id, i + 1)
                if i % 3 == 2:
                    assert_false(view.owner(i))
        for i in range(len(rows)):
            ref row = rows[i]
            assert_false(row.linked())
            assert_false(row.linked[1]())


def test_splice_after_reverse() raises:
    var rows = [ListNode(1), ListNode(2), ListNode(3)]
    var v = IntrusiveLists(Span(rows), 2)
    for i in range(3):
        v.push_back(0, i)
    v.reverse(0)
    v.splice_before(1, None, 0, 2, 2)
    v.reverse(1)
    v.unlink(1, 2)
    v.push_back(0, 2)
    check_links[0](v, 0, [0, 2])
    check_links[0](v, 1, [1])
    for g in [-1, 2, Int.max]:
        with assert_raises(error=HookError.invalid_group):
            v.reverse(g)
    check_links[0](v, 0, [0, 2])
    check_links[0](v, 1, [1])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
