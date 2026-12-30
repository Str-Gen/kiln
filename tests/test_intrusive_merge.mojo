"""Merge memberships in place and use stable sorting as a reference."""

from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import IntrusiveLists, ListNode, HookError
from list_hook_model import check_links
from lifetime_probe import LifetimeProbe


def test_stable_merge() raises:
    var rows = List[ListNode[Int, 2]]()
    for i in range(65):
        rows.append(ListNode[Int, 2](i % 7))

    def before(a: Int, b: Int) -> Bool:
        return a % 7 < b % 7

    for n in range(66):
        for split in range(n + 1):
            var v = IntrusiveLists(Span(rows)[:n], 2)
            var expect = List[Int]()
            var all_ids = List[Int]()
            for group in range(2):
                for key in range(7):
                    for i in range(n):
                        if (i < split) == (group == 0) and i % 7 == key:
                            v.push_back(group, i)
                            expect.append(i)
                            v.push_back[1](1, i)
                            all_ids.append(i)
            sort[stable=True](expect, before)
            v.merge(0, 1)
            check_links[0](v, 0, expect)
            check_links[0](v, 1, [])
            check_links[1](v, 1, all_ids)
            v.merge(0, 0)
            v.merge(0, 1)
            check_links[0](v, 0, expect)


def _merge_owners(drops: ArcPointer[List[Int]], moves: ArcPointer[Int]) raises:
    var rows = List[ListNode[LifetimeProbe, 2]]()
    for i in range(200):
        rows.append(ListNode[LifetimeProbe, 2](LifetimeProbe(i, drops, moves)))
    var v = IntrusiveLists(Span(rows), 2)
    for i in range(200):
        v.push_front[1](i % 2, i)
    var calls = 0

    def before(a: LifetimeProbe, b: LifetimeProbe) {mut calls} -> Bool:
        calls += 1
        return a.id // 4 > b.id // 4

    var baseline = moves[]
    v.merge[1](1, 0, less=before)
    assert_true(calls <= 199)
    var expect = List[Int]()
    for group in range(49, -1, -1):
        for i in [3, 1, 2, 0]:
            expect.append(4 * group + i)
    check_links[1](v, 1, expect)
    check_links[1](v, 0, [])
    for i in range(200):
        assert_equal(v.value(i).id, i)
        assert_equal(drops[][i], 0)
    assert_equal(moves[], baseline)


def test_move_only() raises:
    var drops = ArcPointer(List[Int](length=200, fill=0))
    var moves = ArcPointer(0)
    _merge_owners(drops, moves)
    for n in drops[]:
        assert_equal(n, 1)


def test_rejected_groups_and_reuse() raises:
    var rows = [ListNode(2), ListNode(3), ListNode(1)]
    var v = IntrusiveLists(Span(rows), 2)
    v.push_back(1, 0)
    v.push_back(1, 1)
    with assert_raises(error=HookError.invalid_group):
        v.merge(-1, -1)
    with assert_raises(error=HookError.invalid_group):
        v.merge(1, 2)
    check_links[0](v, 1, [0, 1])
    v.merge(0, 1)
    v.push_back(1, 2)
    v.merge(0, 1)
    v.unlink(0, 2)
    check_links[0](v, 0, [0, 1])
    check_links[0](v, 1, [])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
