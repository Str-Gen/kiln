from std.memory import ArcPointer
from lifetime_probe import LifetimeProbe
from std.collections import Span
from std.testing import TestSuite, assert_equal, assert_raises, assert_false
from datastructures import IntrusiveLists, ListNode, HookError


@fieldwise_init
struct Job(Movable):
    var id: Int


def test_order_move_and_drop() raises:
    var storage = [ListNode(Job(3)), ListNode(Job(4)), ListNode(Job(8))]
    assert_false(storage[0].linked())
    var view = IntrusiveLists(Span(storage), 2)
    assert_false(view.first(0))
    view.push_back(0, 1)
    view.push_front(0, 0)
    view.insert_before(0, 1, 2)
    var moved = view^
    assert_equal(moved.size(0), 3)
    assert_equal(moved.after(0, 0).value(), 2)
    assert_equal(moved.before(0, 1).value(), 2)
    assert_false(moved.after(0, 1))
    assert_false(moved.before(0, 0))
    moved.value(2).id = 42
    moved.unlink(0, 1)
    assert_equal(moved.last(0).value(), 2)
    assert_false(moved.owner(1))
    moved.push_front(1, 1)
    assert_equal(moved.owner(1).value(), 1)
    assert_equal(storage[2].value.id, 42)
    for i in range(len(storage)):
        assert_false(storage[i].linked())


def test_bad_request_preserves_membership() raises:
    var records = [ListNode(0), ListNode(1)]
    with assert_raises[HookError]():
        _ = IntrusiveLists(Span(records), 0)
    var lists = IntrusiveLists(Span(records), 2)
    lists.push_back(0, 1)
    with assert_raises[HookError]():
        lists.push_front(1, 1)
    with assert_raises[HookError]():
        lists.insert_before(1, 1, 0)
    with assert_raises[HookError]():
        lists.unlink(1, 1)
    with assert_raises[HookError]():
        lists.unlink(0, 0)
    for bad in [-1, 2, Int.max]:
        with assert_raises[HookError]():
            _ = lists.first(bad)
        with assert_raises[HookError]():
            lists.push_back(1, bad)
    assert_equal(lists.size(0), 1)
    assert_false(lists.owner(0))
    lists.clear(0)
    assert_false(lists.last(0))
    lists.push_front(0, 0)
    lists.unlink(0, 0)
    assert_equal(lists.size(0), 0)


def test_claim_and_release_slice() raises:
    var rows = [ListNode(4), ListNode(5), ListNode(6)]
    var span = Span(rows)
    var left = IntrusiveLists(span[1:])
    with assert_raises[HookError]():
        _ = IntrusiveLists(span)
    var right = IntrusiveLists(span[:1])
    right.push_back(0, 0)
    left.push_back(0, 1)
    assert_equal(left.value(1), 6)
    assert_equal(right.value(0), 4)
    var whole = IntrusiveLists(span)
    whole.push_front(0, 1)
    assert_equal(whole.value(1), 5)


def test_relink_preserves_payload_lifetimes_and_addresses() raises:
    var drops = ArcPointer(List[Int](length=17, fill=0))
    var moves = ArcPointer(0)
    var rows = List[ListNode[LifetimeProbe, 2]]()
    var addresses = List[Int]()
    for i in range(17):
        rows.append(ListNode[LifetimeProbe, 2](LifetimeProbe(i, drops, moves)))
    for i in range(17):
        addresses.append(Int(Pointer(to=rows[i].value)))
    var before = moves[]
    var lists = IntrusiveLists(Span(rows), 2)
    for i in range(17):
        lists.push_back[0](0, i)
        lists.push_front[1](1, i)
    for k in range(256):
        lists.splice_before[0](1, None, 0, 0, 17)
        lists.splice_before[0](0, None, 1, 0, 17)
        lists.unlink[1](1, k % 17)
        lists.push_back[1](1, k % 17)
    for i in range(17):
        assert_equal(Int(Pointer(to=lists.value(i))), addresses[i])
        assert_equal(drops[][i], 0)
    _ = lists^
    assert_equal(moves[], before)
    _ = rows^
    for i in range(17):
        assert_equal(drops[][i], 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
