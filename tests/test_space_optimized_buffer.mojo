from std.collections import Deque
from std.memory import ArcPointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import SpaceOptimizedBuffer
from lifetime_probe import LifetimeProbe


def test_reservations() raises:
    var q = SpaceOptimizedBuffer[Int](35)
    var caps = [2, 2, 4, 4, 8, 8, 8, 8, 16, 16, 16, 16, 16, 16, 16, 16]
    assert_equal(q.reserved_capacity(), 0)
    for i in range(36):
        var out = q.append(i)
        assert_equal(Bool(out), i == 35)
        if i == 35:
            assert_equal(out.value(), 0)
        if i < 16:
            assert_equal(q.reserved_capacity(), caps[i])
        else:
            assert_equal(q.reserved_capacity(), 32 if i < 32 else 35)
    for i in range(35, 0, -1):
        assert_equal(q.pop(), i)
        var n = i - 1
        var expected = 35
        if n <= 11:
            expected = 17
        if n <= 5:
            expected = 8
        if n <= 2:
            expected = 4
        if n <= 1:
            expected = 2
        if n == 0:
            expected = 0
        assert_equal(q.reserved_capacity(), expected)


def test_all_floors_and_evictions() raises:
    var seed = UInt64(71093)
    for cap in range(21):
        for floor in range(cap + 1):
            var q = SpaceOptimizedBuffer[Int](cap, min_capacity=floor)
            var oracle = Deque[Int]()
            assert_equal(q.capacity(), cap)
            assert_equal(q.min_capacity(), floor)
            assert_equal(q.reserved_capacity(), floor)
            for i in range(300):
                seed = seed * 6364136223846793005 + 1442695040888963407
                var op = Int(seed >> 60)
                if op < 10 or not len(oracle):
                    var left = op % 2 == 0
                    var old: Optional[Int]
                    if left:
                        old = q.appendleft(i)
                        oracle.appendleft(i)
                    else:
                        old = q.append(i)
                        oracle.append(i)
                    assert_equal(Bool(old), len(oracle) > cap)
                    if len(oracle) > cap:
                        var x = oracle.pop() if left else oracle.popleft()
                        assert_equal(old.value(), x)
                elif op < 13:
                    assert_equal(q.popleft(), oracle.popleft())
                else:
                    assert_equal(q.pop(), oracle.pop())
                assert_equal(len(q), len(oracle))
                assert_true(q.reserved_capacity() >= max(len(q), floor))
                assert_true(q.reserved_capacity() <= cap)
                for k in range(len(q)):
                    assert_equal(q[k], oracle[k])
            q.clear()
            assert_equal(q.reserved_capacity(), floor)
            assert_equal(len(q), 0)


def test_validation_and_independent_copy() raises:
    for bad in [-1, Int.max]:
        with assert_raises():
            _ = SpaceOptimizedBuffer[Int](bad)
    for bad in [-1, 6]:
        with assert_raises():
            _ = SpaceOptimizedBuffer[Int](5, min_capacity=bad)
    var q = SpaceOptimizedBuffer[String](7, min_capacity=1)
    with assert_raises():
        _ = q.pop()
    with assert_raises():
        _ = q.popleft()
    assert_false(Bool(q.append("alpha")))
    assert_false(Bool(q.appendleft("beta")))
    var saved = q.copy()
    assert_equal(saved.reserved_capacity(), q.reserved_capacity())
    q[0] = "changed"
    q.clear()
    assert_equal(saved[0], "beta")
    assert_equal(saved[1], "alpha")
    for bad in [-1, 2]:
        with assert_raises():
            _ = saved[bad].copy()


def test_moves_and_destruction() raises:
    var drops = ArcPointer(List[Int](length=2050, fill=0))
    var moves = ArcPointer(0)
    var q = SpaceOptimizedBuffer[LifetimeProbe](1023, min_capacity=2)
    for i in range(2049):
        if i % 2 == 0:
            _ = q.append(LifetimeProbe(i, drops, moves))
        else:
            _ = q.appendleft(LifetimeProbe(i, drops, moves))
    var before = moves[]
    var other = q^
    assert_equal(moves[], before)
    for i in range(997):
        if i % 2 == 0:
            _ = other.popleft()
        else:
            _ = other.pop()
    other.clear()
    assert_equal(other.reserved_capacity(), 2)
    assert_true(moves[] > before)
    assert_true(moves[] < 2049 * 32)
    var empty = SpaceOptimizedBuffer[LifetimeProbe](0)
    var unused = empty.append(LifetimeProbe(2049, drops, moves))
    assert_equal(unused.value().id, 2049)
    _ = unused^
    for v in drops[]:
        assert_equal(v, 1)


def test_enqueue_and_dequeue() raises:
    var q = SpaceOptimizedBuffer[Int](30)
    with assert_raises():
        _ = q.dequeue()
    var state = UInt64(12)
    var added = 0
    var removed = 0
    for _ in range(2000):
        state = state * 6364136223846793005 + 1442695040888963407
        if len(q) < 30 and (state >> 63 or added == removed):
            assert_false(q.enqueue(added))
            added += 1
        else:
            assert_equal(q.dequeue(), removed)
            removed += 1
        assert_equal(len(q), added - removed)


def test_enqueue_displaces_oldest() raises:
    var q = SpaceOptimizedBuffer[Int](2)
    _ = q.enqueue(1)
    _ = q.enqueue(2)
    assert_equal(q.enqueue(3).value(), 1)
    assert_equal(q.dequeue(), 2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
