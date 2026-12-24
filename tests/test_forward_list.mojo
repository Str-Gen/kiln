"""Stable predecessor cursors, single-link edits and value lifetimes."""
from std.collections import LinkedList
from std.memory import ArcPointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import (
    ForwardList,
    ForwardCursor,
    ForwardListError,
    partial_sort_copy,
)
from lifetime_probe import LifetimeProbe


def _check(
    q: ForwardList[Int], cursors: List[ForwardCursor], order: List[Int]
) raises:
    assert_equal(len(q), len(order))
    var p = q.before_begin()
    assert_true(q.contains(p))
    for id in order:
        assert_equal(q.value_after(p), id)
        var next = q.next(p)
        assert_true(Bool(next))
        p = next.value().copy()
        assert_true(p == cursors[id])
        assert_true(q.contains(p))
        assert_equal(q[p], id)
    assert_false(Bool(q.next(p)))


def test_all_splices_and_reversals() raises:
    for n in range(1, 11):
        for i in range(n):
            for j in range(n + 1):
                var q = ForwardList[Int]()
                var head = q.before_begin()
                var p = head.copy()
                var order = List[Int]()
                var keys = List[ForwardCursor]()
                for k in range(n):
                    p = q.insert_after(p, k)
                    order.append(k)
                    keys.append(p.copy())
                var source = head.copy() if i == 0 else keys[i - 1].copy()
                var target = head.copy() if j == 0 else keys[j - 1].copy()
                q.splice_after(target, source)
                if i != j and i + 1 != j:
                    _ = order.pop(i)
                    order.insert(j - Int(j > i), i)
                _check(q, keys, order)
                order.reverse()
                q.reverse()
                _check(q, keys, order)


def test_random_edits_against_stdlib_and_list() raises:
    var q = ForwardList[Int]()
    var ref_list = LinkedList[Int]()
    var head = q.before_begin()
    var keys = List[ForwardCursor]()
    var order = List[Int]()
    var seed = UInt64(456)
    for _ in range(2500):
        seed = seed * 6364136223846793005 + 1442695040888963407
        var insert = not order or (len(order) < 110 and (seed >> 61) < 5)
        var i = Int((seed >> 19) % UInt64(len(order) + Int(insert)))
        var p = head.copy() if not i else keys[order[i - 1]].copy()
        if insert:
            var id = len(keys)
            var key = q.insert_after(p, id)
            order.insert(i, id)
            keys.append(key^)
            ref_list.insert(i, id)
        else:
            var id = order.pop(i)
            assert_equal(q.erase_after(p), id)
            assert_equal(ref_list.pop(i), id)
            assert_false(q.contains(keys[id]))
        _check(q, keys, order)
        var j = 0
        for id in ref_list:
            assert_equal(id, order[j])
            j += 1
        assert_equal(j, len(order))


def test_invalid_predecessors_and_head_edges() raises:
    var q = ForwardList[Int]()
    var head = q.before_begin()
    assert_false(Bool(q.next(head)))
    with assert_raises(error=ForwardListError.no_successor):
        _ = q.value_after(head)
    with assert_raises(error=ForwardListError.no_successor):
        _ = q.pop_front()
    with assert_raises(error=ForwardListError.invalid_capacity):
        q.reserve_slots(-1)
    with assert_raises(error=ForwardListError.invalid_capacity):
        q.reserve_slots(Int.max)
    with assert_raises(error=ForwardListError.invalid_cursor):
        _ = q[head]
    var stale = q.push_front(1)
    assert_equal(q.pop_front(), 1)
    var a = q.push_front(9)
    q[a] = 11
    var b = q.insert_after(a, 5)
    var other = ForwardList[Int]()
    var bad = List[ForwardCursor]()
    bad.append(other.before_begin())
    bad.append(other.push_front(5))
    bad.append(stale^)
    for key in bad:
        assert_false(q.contains(key))
        with assert_raises(error=ForwardListError.invalid_cursor):
            _ = q.next(key)
        with assert_raises(error=ForwardListError.invalid_cursor):
            _ = q.value_after(key)
        with assert_raises(error=ForwardListError.invalid_cursor):
            _ = q[key]
        with assert_raises(error=ForwardListError.invalid_cursor):
            _ = q.insert_after(key, 12)
        with assert_raises(error=ForwardListError.invalid_cursor):
            _ = q.erase_after(key)
        with assert_raises(error=ForwardListError.invalid_cursor):
            q.splice_after(head, key)
        with assert_raises(error=ForwardListError.invalid_cursor):
            q.splice_after(key, head)
        assert_equal(q[a], 11)
        assert_true(q.next(a).value() == b)
        assert_equal(len(q), 2)
    with assert_raises(error=ForwardListError.no_successor):
        q.splice_after(head, b)
    with assert_raises(error=ForwardListError.no_successor):
        _ = q.erase_after(b)
    with assert_raises(error=ForwardListError.no_successor):
        _ = q.value_after(b)
    ref second = q.value_after(a)
    second = 17
    assert_equal(q[b], 17)
    ref first = q.value_after(head)
    first = 23
    var moved = q^
    assert_true(moved.contains(head))
    assert_true(moved.contains(a))
    assert_equal(moved.pop_front(), 23)
    assert_equal(moved.erase_after(head), 17)
    assert_false(moved.contains(b))
    assert_false(moved.contains(a))


def test_drop_and_reuse_no_relink_moves() raises:
    var drops = ArcPointer(List[Int](length=258, fill=0))
    var moves = ArcPointer(0)
    var q = ForwardList[LifetimeProbe]()
    q.reserve_slots(256)
    var head = q.before_begin()
    var keys = List[ForwardCursor]()
    for i in range(256):
        keys.append(q.push_front(LifetimeProbe(i, drops, moves)))
    var before = moves[]
    for _ in range(64):
        q.splice_after(keys[0], head)
        q.reverse()
    assert_equal(moves[], before)
    var moved = q^
    moved.clear()
    assert_true(moved.contains(head))
    for i in range(256):
        assert_equal(drops[][i], 1)
        assert_false(moved.contains(keys[i]))
    var re = moved.insert_after(head, LifetimeProbe(256, drops, moves))
    _ = moved.insert_after(re, LifetimeProbe(257, drops, moves))
    assert_equal(moved.value_after(head).id, 256)
    assert_equal(moved.value_after(re).id, 257)
    var saved = moved.pop_front()
    assert_equal(saved.id, 256)
    _ = moved^
    assert_equal(drops[][256], 0)
    assert_equal(drops[][257], 1)
    _ = saved^
    for v in drops[]:
        assert_equal(v, 1)


def test_invalid_insert_drops_only_the_argument() raises:
    var drops = ArcPointer(List[Int](length=2, fill=0))
    var moves = ArcPointer(0)
    var a = ForwardList[LifetimeProbe]()
    var b = ForwardList[Int]()
    var key = a.push_front(LifetimeProbe(0, drops, moves))
    with assert_raises(error=ForwardListError.invalid_cursor):
        _ = a.insert_after(b.before_begin(), LifetimeProbe(1, drops, moves))
    assert_equal(a[key].id, 0)
    assert_equal(drops[][0], 0)
    assert_equal(drops[][1], 1)
    _ = a^
    assert_equal(drops[][0], 1)


def test_borrow_and_drain_orders() raises:
    var q = ForwardList[Int]()
    var out = List[Int]()
    for x in q:
        out.append(x)
    assert_equal(len(out), 0)
    for i in range(32):
        _ = q.push_front(i)
    for x in q:
        out.append(x)
    assert_equal(len(q), 32)
    assert_equal(len(out), 32)
    for i in range(32):
        assert_equal(out[i], 31 - i)
    q.reverse()
    var cursor = iter(q^)
    for i in range(32):
        var bounds = cursor.bounds()
        assert_equal(bounds[0], 32 - i)
        assert_equal(bounds[1].value(), 32 - i)
        assert_equal(cursor.__next__(), i)
    with assert_raises():
        _ = cursor.__next__()


def test_borrow_move_only_and_consume_prefix() raises:
    var drops = ArcPointer(List[Int](length=65, fill=0))
    var moves = ArcPointer(0)
    var q = ForwardList[LifetimeProbe]()
    for i in range(65):
        _ = q.push_front(LifetimeProbe(i, drops, moves))
    var seen = 0
    var before = moves[]
    for record in q:
        assert_equal(record.id, 64 - seen)
        seen += 1
    assert_equal(seen, 65)
    assert_equal(before, moves[])
    var feed = iter(q^)
    var selected = partial_sort_copy(feed, 4, lambda a, b: a.id < b.id)
    assert_equal(len(selected), 4)
    for i in range(65):
        if i < 4:
            assert_equal(selected[i].id, i)
            assert_equal(drops[][i], 0)
        else:
            assert_equal(drops[][i], 1)
    _ = selected^
    for v in drops[]:
        assert_equal(v, 1)


def test_borrow_reuse_and_selection() raises:
    var q = ForwardList[String]()
    var last = q.push_front("c")
    _ = q.push_front("a")
    _ = q.push_front("b")
    var feed = iter(q)
    assert_equal(feed.bounds()[0], 3)
    var selected = partial_sort_copy(feed, 2)
    assert_equal(len(selected), 2)
    assert_equal(selected[0], "a")
    assert_equal(selected[1], "b")
    assert_equal(feed.bounds()[1].value(), 0)
    with assert_raises():
        _ = feed.__next__()
    assert_equal(len(q), 3)
    q[last] = "d"
    q.reverse()
    var checked = iter(q)
    ref x = checked.__next__()
    assert_equal(x, "d")
    assert_equal(checked.bounds()[0], 2)
    assert_equal(q.pop_front(), "d")
    q.clear()
    _ = q.push_front("x")
    for item in q:
        assert_equal(item, "x")


def test_drain_early_exit() raises:
    var drops = ArcPointer(List[Int](length=4, fill=0))
    var moves = ArcPointer(0)
    var q = ForwardList[LifetimeProbe]()
    for i in range(4):
        _ = q.push_front(LifetimeProbe(i, drops, moves))
    var it = iter(q^)
    var a = it.__next__()
    _ = it^
    assert_equal(a.id, 3)
    for i in range(3):
        assert_equal(drops[][i], 1)
    assert_equal(drops[][3], 0)
    _ = a^
    assert_equal(drops[][3], 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
