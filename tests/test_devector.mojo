from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import DeVector
from std.collections.deque import Deque
from lifetime_probe import LifetimeProbe
from std.memory import ArcPointer


def test_churn() raises:
    var v = DeVector[Int]()
    var q = Deque[Int]()
    with assert_raises():
        _ = v.pop()
    with assert_raises():
        _ = v.popleft()
    with assert_raises():
        v.reserve(-1)
    with assert_raises():
        v.reserve(Int.max)
    v.reserve(19)
    assert_true(v.capacity() >= 19)
    var s = UInt64(41)
    for i in range(6000):
        s = s * 6364136223846793005 + 1442695040888963407
        if i < 500 or (s >> 32) % 2 == 0:
            v.appendleft(i)
            q.appendleft(i)
        else:
            v.append(i)
            q.append(i)
        if i >= 500:
            if i < 2000 or (s >> 40) % 2 == 0:
                assert_equal(v.pop(), q.pop())
            else:
                assert_equal(v.popleft(), q.popleft())
        assert_equal(len(v), len(q))
        assert_true(v._buffer._head + len(v) <= v.capacity())
        if i % 29 == 0:
            var snap = List[Int]()
            for j in range(len(q)):
                snap.append(q[j])
            for j in range(len(q)):
                assert_equal(v[j], snap[j])
    with assert_raises():
        _ = v[len(v)]


def exercise(d: ArcPointer[List[Int]], m: ArcPointer[Int]) raises:
    var v = DeVector[LifetimeProbe]()
    for i in range(1024):
        v.appendleft(LifetimeProbe(i, d, m))
    v.reserve(5000)
    for i in range(512):
        assert_equal(v.popleft().id, 1023 - i)


def test_lifetime() raises:
    var d = ArcPointer(List[Int](length=1024, fill=0))
    var m = ArcPointer(0)
    exercise(d, m)
    for count in d[]:
        assert_equal(count, 1)
    assert_true(m[] < 50000)


def test_enqueue_and_dequeue() raises:
    var q = DeVector[Int]()
    with assert_raises():
        _ = q.dequeue()
    var state = UInt64(12)
    var added = 0
    var removed = 0
    for _ in range(2000):
        state = state * 6364136223846793005 + 1442695040888963407
        if len(q) < 30 and (state >> 63 or added == removed):
            q.enqueue(added)
            added += 1
        else:
            assert_equal(q.dequeue(), removed)
            removed += 1
        assert_equal(len(q), added - removed)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
