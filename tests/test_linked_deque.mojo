from std.collections import Deque
from std.memory import ArcPointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import LinkedDeque, SlotKey
from lifetime_probe import LifetimeProbe


def _check(q: LinkedDeque[Int], keys: List[SlotKey], order: List[Int]) raises:
    assert_equal(len(q), len(order))
    var forward = q.front_key()
    var backward = q.back_key()
    for i in range(len(order)):
        assert_true(Bool(forward) and Bool(backward))
        var a = forward.value().copy()
        var b = backward.value().copy()
        assert_true(a == keys[order[i]])
        assert_true(b == keys[order[len(order) - 1 - i]])
        assert_equal(q[a], order[i])
        assert_equal(q[b], order[len(order) - 1 - i])
        forward = q.next_key(a)
        backward = q.previous_key(b)
    assert_false(Bool(forward))
    assert_false(Bool(backward))


def test_every_pair_and_position() raises:
    for n in range(1, 11):
        for i in range(n):
            for j in range(n):
                for after in range(2):
                    var q = LinkedDeque[Int]()
                    var order = List[Int]()
                    var keys = List[SlotKey]()
                    for k in range(n):
                        keys.append(q.append(k))
                        order.append(k)
                    if after:
                        q.move_after(keys[i], keys[j])
                    else:
                        q.move_before(keys[i], keys[j])
                    if i != j:
                        _ = order.pop(i)
                        order.insert(j - Int(i < j) + after, i)
                    _check(q, keys, order)
                    assert_equal(q.remove(keys[i]), i)
                    var pos = 0
                    while order[pos] != i:
                        pos += 1
                    _ = order.pop(pos)
                    _check(q, keys, order)


def test_churn_and_self_moves() raises:
    var q = LinkedDeque[Int]()
    var keys = List[SlotKey]()
    var order = List[Int]()
    var seed = UInt64(9101)
    for _ in range(2048):
        seed = seed * 6364136223846793005 + 1442695040888963407
        var op = Int(seed >> 61)
        if not order or op < 3:
            var id = len(keys)
            if op == 0:
                keys.append(q.appendleft(id))
                order.insert(0, id)
            else:
                keys.append(q.append(id))
                order.append(id)
        else:
            var i = Int((seed >> 32) % UInt64(len(order)))
            var j = Int((seed >> 16) % UInt64(len(order)))
            var id = order[i]
            if op < 5:
                assert_equal(q.remove(keys[id]), id)
                _ = order.pop(i)
                assert_false(q.contains(keys[id]))
            else:
                var other = order[j]
                if op == 5:
                    q.move_after(keys[id], keys[other])
                else:
                    q.move_before(keys[id], keys[other])
                if i != j:
                    _ = order.pop(i)
                    order.insert(j - Int(i < j) + Int(op == 5), id)
        _check(q, keys, order)


def test_stdlib_ends_and_invalid_keys() raises:
    var q = LinkedDeque[Int]()
    var other = LinkedDeque[Int]()
    var direct = Deque[Int]()
    with assert_raises():
        _ = q.pop()
    with assert_raises():
        _ = q.popleft()
    for i in range(1025):
        if i % 2:
            _ = q.appendleft(i)
            direct.appendleft(i)
        else:
            _ = q.append(i)
            direct.append(i)
    for i in range(1025):
        if i % 3:
            assert_equal(q.popleft(), direct.popleft())
        else:
            assert_equal(q.pop(), direct.pop())
    var bad = q.append(7)
    _ = q.pop()
    var k = q.append(8)
    var foreign = other.append(10)
    q[k] = 9
    for invalid in [bad.copy(), foreign.copy()]:
        with assert_raises():
            q.move_before(k, invalid)
        with assert_raises():
            q.move_after(invalid, k)
        with assert_raises():
            q.move_before(invalid, invalid)
        with assert_raises():
            _ = q.next_key(invalid)
        with assert_raises():
            _ = q.remove(invalid)
        assert_equal(q[k], 9)
        assert_equal(len(q), 1)
    assert_equal(q.pop(), 9)
    assert_false(Bool(q.front_key()))
    assert_false(Bool(q.back_key()))


def test_no_payload_moves_during_relink() raises:
    var d = ArcPointer(List[Int](length=3, fill=0))
    var m = ArcPointer(0)
    var q = LinkedDeque[LifetimeProbe]()
    var a = q.append(LifetimeProbe(0, d, m))
    var b = q.append(LifetimeProbe(1, d, m))
    var c = q.appendleft(LifetimeProbe(2, d, m))
    var before = m[]
    for _ in range(1024):
        q.move_after(c, b)
        q.move_before(c, a)
    assert_equal(before, m[])
    var moved = q^
    assert_equal(moved.remove(b).id, 1)
    assert_equal(moved[a].id, 0)
    assert_equal(moved[c].id, 2)
    _ = moved^
    for n in d[]:
        assert_equal(n, 1)


def test_enqueue_and_dequeue() raises:
    var q = LinkedDeque[Int]()
    with assert_raises():
        _ = q.dequeue()
    var state = UInt64(12)
    var added = 0
    var removed = 0
    for _ in range(2000):
        state = state * 6364136223846793005 + 1442695040888963407
        if len(q) < 30 and (state >> 63 or added == removed):
            var key = q.enqueue(added)
            assert_equal(q[key], added)
            added += 1
        else:
            assert_equal(q.dequeue(), removed)
            removed += 1
        assert_equal(len(q), added - removed)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
