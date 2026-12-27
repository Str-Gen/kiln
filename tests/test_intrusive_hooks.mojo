from std.collections import Span
from std.testing import TestSuite, assert_equal, assert_raises, assert_false
from datastructures import IntrusiveLists, ListNode, HookError


def test_order_independent_of_second_hook() raises:
    var records = List[ListNode[Int, 2]]()
    for i in range(63):
        records.append(ListNode[Int, 2](i))
    var lists = IntrusiveLists(Span(records), 2)
    for i in range(63):
        lists.push_back[0](0, i)
        lists.push_front[1](i % 2, i)
    lists.splice_before[0](1, None, 0, 4, 50)
    for i in range(0, 63, 3):
        lists.unlink[1](i % 2, i)
        lists.push_front[1](1 - i % 2, i)
    assert_equal(lists.size[0](0), 13)
    assert_equal(lists.size[0](1), 50)
    assert_equal(lists.after[0](0, 3).value(), 54)
    assert_equal(lists.first[1](0).value(), 57)
    assert_equal(lists.first[1](1).value(), 60)
    lists.clear[1](0)
    lists.clear[1](1)
    for i in range(63):
        assert_false(lists.owner[1](i))
        assert_equal(lists.owner[0](i).value(), Int(4 <= i < 54))
    for i in range(len(records)):
        assert_false(records[i].linked[0]())
        assert_false(records[i].linked[1]())


def test_each_hook_has_its_own_owner() raises:
    var data = [ListNode[Int, 3](1)]
    var lists = IntrusiveLists(Span(data), 3)
    lists.push_back[2](1, 0)
    with assert_raises[HookError]():
        lists.unlink[0](1, 0)
    lists.push_front[0](0, 0)
    lists.push_back[1](2, 0)
    with assert_raises[HookError]():
        lists.push_back[2](0, 0)
    assert_equal(lists.owner[0](0).value(), 0)
    assert_equal(lists.owner[1](0).value(), 2)
    assert_equal(lists.owner[2](0).value(), 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
