"""Binding is exclusive and all-or-nothing. It never relocates values."""

from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_false, assert_raises

from datastructures import TreapNode, HookError, IntrusiveTreap
from lifetime_probe import LifetimeProbe


def test_empty_and_rejected_indices() raises:
    var rows = List[TreapNode[Int, Int8, Int]]()
    var empty = IntrusiveTreap(Span(rows))
    assert_false(empty.root())
    assert_equal(len(empty), 0)
    assert_equal(empty.capacity(), 0)
    with assert_raises(error=HookError.invalid_index):
        _ = empty.linked(0)
    _ = empty^
    rows.append(TreapNode(1, Int8(-2), 7))
    var index = IntrusiveTreap(Span(rows))
    for bad in [-1, 1, Int.min, Int.max]:
        with assert_raises(error=HookError.invalid_index):
            _ = index.linked(bad)
        with assert_raises(error=HookError.invalid_index):
            _ = index.key(bad)
        with assert_raises(error=HookError.invalid_index):
            _ = index.priority(bad)
        with assert_raises(error=HookError.invalid_index):
            _ = index.value(bad)
    assert_equal(index.priority(0), Int8(-2))
    assert_equal(index.key(0), 1)
    assert_equal(index.value(0), 7)
    assert_false(index.linked(0))


def test_bind_transaction_and_move() raises:
    var rows = List[TreapNode[String, Int, String]]()
    for i in range(8):
        rows.append(TreapNode(String(i % 3), 9 - i, String(i)))
    var all_rows = Span(rows)
    var tail = IntrusiveTreap(all_rows[3:])
    with assert_raises(error=HookError.already_bound):
        _ = IntrusiveTreap(all_rows[:4])
    var head = IntrusiveTreap(all_rows[:3])
    head.value(1) += "!"
    assert_equal(tail.key(0), "0")
    assert_equal(tail.capacity(), 5)
    var moved = tail^
    with assert_raises(error=HookError.already_bound):
        _ = IntrusiveTreap(all_rows[7:])
    assert_equal(moved.priority(4), 2)
    assert_equal(moved.value(4), "7")
    assert_equal(head.value(1), "1!")
    _ = head^
    _ = moved^
    var again = IntrusiveTreap(all_rows)
    assert_equal(again.capacity(), 8)
    assert_equal(len(again), 0)
    assert_equal(again.value(1), "1!")
    _ = again^
    for i in range(len(rows)):
        assert_false(rows[i].bound())
        assert_false(rows[i].linked())


def test_no_payload_transfer() raises:
    var moves = ArcPointer(0)
    var drops = ArcPointer(List[Int](length=31, fill=0))
    var rows = List[TreapNode[Int, String, LifetimeProbe]]()
    var addresses = List[Int]()
    for i in range(31):
        rows.append(
            TreapNode(31 - i, String(i % 7), LifetimeProbe(i, drops, moves))
        )
    for i in range(31):
        addresses.append(Int(Pointer(to=rows[i].value)))
    var before = moves[]
    for start in range(32):
        var index = IntrusiveTreap(rows[start:])
        for i in range(index.capacity()):
            assert_equal(index.key(i), 31 - start - i)
            assert_equal(index.priority(i), String((start + i) % 7))
            assert_equal(index.value(i).id, start + i)
            assert_equal(Int(Pointer(to=index.value(i))), addresses[start + i])
            assert_false(index.linked(i))
    assert_equal(moves[], before)
    assert_equal(drops[], List[Int](length=31, fill=0))
    rows.clear()
    assert_equal(drops[], List[Int](length=31, fill=1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
