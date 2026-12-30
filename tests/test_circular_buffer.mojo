"""Bounded Deque is an independent logical model for positive limits."""

from std.collections.deque import Deque
from std.memory import ArcPointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_false,
    assert_raises,
    assert_true,
)
from datastructures import BoundedQueue, CircularBuffer
from lifetime_probe import LifetimeProbe


def check(buffer: CircularBuffer[Int], model: Deque[Int], cap: Int) raises:
    assert_equal(buffer.capacity(), cap)
    assert_equal(len(buffer), len(model))
    var index = 0
    for value in buffer:
        assert_equal(value, model[index])
        assert_equal(buffer[index], model[index])
        index += 1
    assert_equal(index, len(model))
    var first, second = buffer.chunks()
    assert_equal(len(first) + len(second), len(model))
    for i in range(len(first)):
        assert_equal(first[i], model[i])
    for i in range(len(second)):
        assert_equal(second[i], model[i + len(first)])
    var snapshot = buffer.to_list()
    assert_equal(len(snapshot), len(model))
    for i in range(len(snapshot)):
        assert_equal(snapshot[i], model[i])


def exercise(cap: Int) raises:
    var buffer = CircularBuffer[Int](cap)
    var storage = Int(buffer._storage.unsafe_ptr())
    var model = Deque[Int](maxlen=cap)
    var state = UInt64(20261221)
    for step in range(5000):
        state = state * 6364136223846793005 + 1442695040888963407
        var op = Int(state >> 32) % 23
        if step < 3 * cap:
            op = 0
        elif step < 6 * cap:
            op = 1
        elif step < 9 * cap:
            op = step % 2
        if op < 16:
            var left = op % 2 != 0
            var evicted: Optional[Int] = None
            if cap == 0:
                evicted = step
            else:
                if len(model) == cap:
                    evicted = model[len(model) - 1 if left else 0]
                if left:
                    model.appendleft(step)
                else:
                    model.append(step)
            var actual = buffer.appendleft(step) if left else buffer.append(
                step
            )
            assert_equal(actual, evicted)
        elif op < 20:
            if len(model) == 0:
                with assert_raises():
                    _ = buffer.pop()
                with assert_raises():
                    _ = buffer.popleft()
            elif op % 2:
                assert_equal(buffer.popleft(), model.popleft())
            else:
                assert_equal(buffer.pop(), model.pop())
        elif op == 22:
            buffer.clear()
            buffer.clear()
            model.clear()
        elif len(model):
            var i = Int(state % UInt64(len(model)))
            if op == 20:
                buffer[i] = -step
                model[i] = -step
            else:
                assert_equal(buffer[i], model[i])
        check(buffer, model, cap)
        assert_equal(Int(buffer._storage.unsafe_ptr()), storage)


def test_every_transition_against_deque() raises:
    for cap in [0, 1, 2, 3, 7, 16, 17, 31, 64, 129]:
        exercise(cap)


def test_invalid_operations_and_rejecting_queue() raises:
    with assert_raises():
        _ = CircularBuffer[Int](-1)
    with assert_raises():
        _ = CircularBuffer[Int]((1 << 62) - 1)
    var b = CircularBuffer[String](1)
    with assert_raises():
        _ = b.pop()
    with assert_raises():
        _ = b.popleft()
    assert_false(Bool(b.append("old")))
    with assert_raises():
        _ = b[-1]
    with assert_raises():
        _ = b[len(b)]
    assert_equal(b.appendleft("new").value(), "old")
    assert_equal(b[0], "new")
    var fifo = BoundedQueue[String](1)
    fifo.push("old")
    with assert_raises():
        fifo.push("new")
    assert_equal(fifo.pop(), "old")


def test_wrapped_copies_and_mutation() raises:
    var b = CircularBuffer[List[String]](3)
    _ = b.append(["a"])
    _ = b.append(["b"])
    _ = b.append(["c"])
    var evicted = b.append(["d"])
    var copy = b.copy()
    var owned = b.to_list()
    assert_equal(List(b), owned)
    var first, second = b.chunks()
    assert_equal(len(first), 2)
    assert_equal(len(second), 1)
    b[0].append("e")
    b[2].append("f")
    for ref value in b:
        value.append("edited")
    assert_equal(b.popleft(), ["b", "e", "edited"])
    assert_equal(b.pop(), ["d", "f", "edited"])
    b.clear()
    assert_equal(evicted.value(), ["a"])
    assert_equal(copy.to_list(), owned)
    assert_equal(copy.capacity(), 3)
    assert_equal(owned, [["b"], ["c"], ["d"]])
    assert_equal(copy.appendleft(["x"]).value(), ["d"])
    assert_equal(copy.pop(), ["c"])


def test_nested_optional_and_zero() raises:
    var zero = CircularBuffer[Optional[Int]](0)
    var displaced = zero.append(None)
    assert_true(Bool(displaced))
    assert_false(Bool(displaced.value()))
    assert_equal(zero.appendleft(7).value().value(), 7)
    assert_equal(len(zero), 0)
    var copy = zero.copy()
    assert_equal(copy.capacity(), 0)
    var one = CircularBuffer[Optional[Int]](1)
    assert_false(Bool(one.append(None)))
    var old = one.appendleft(7)
    assert_true(Bool(old))
    assert_false(Bool(old.value()))
    assert_equal(one.pop().value(), 7)


def test_move_only_eviction_and_destruction() raises:
    var drops = ArcPointer(List[Int](length=11, fill=0))
    var moves = ArcPointer(0)
    var zero = CircularBuffer[LifetimeProbe](0)
    var saved = zero.appendleft(LifetimeProbe(0, drops, moves))
    assert_equal(saved.value().id, 0)
    var b = CircularBuffer[LifetimeProbe](3)
    for i in range(1, 4):
        _ = b.append(LifetimeProbe(i, drops, moves))
    var left = b.append(LifetimeProbe(4, drops, moves))
    var right = b.appendleft(LifetimeProbe(5, drops, moves))
    assert_equal(left.value().id, 1)
    assert_equal(right.value().id, 4)
    var before = moves[]
    var moved = b^
    var ids = List[Int]()
    for row in moved:
        ids.append(row.id)
    assert_equal(ids, [5, 2, 3])
    assert_equal(moves[], before)
    assert_equal(drops[], List[Int](length=11, fill=0))
    _ = moved.appendleft(LifetimeProbe(6, drops, moves))
    assert_equal(drops[][3], 1)
    var taken = moved.pop()
    assert_equal(taken.id, 2)
    _ = moved.append(LifetimeProbe(7, drops, moves))
    moved.clear()
    moved.clear()
    assert_equal(drops[], [0, 0, 0, 1, 0, 1, 1, 1, 0, 0, 0])
    _ = moved.appendleft(LifetimeProbe(8, drops, moves))
    _ = moved.append(LifetimeProbe(9, drops, moves))
    _ = moved.append(LifetimeProbe(10, drops, moves))
    _ = moved^
    _ = left^
    _ = right^
    _ = saved^
    _ = taken^
    assert_equal(drops[], List[Int](length=11, fill=1))


@fieldwise_init
struct Empty(Movable):
    pass


def test_overaligned_and_empty_elements() raises:
    var b = CircularBuffer[SIMD[.float64, 8]](3)
    for i in range(10):
        _ = b.append(SIMD[.float64, 8](Float64(i)))
    assert_equal(b[1][7], Float64(8))
    var empty = CircularBuffer[Empty](1)
    assert_false(Bool(empty.append(Empty())))
    assert_true(Bool(empty.append(Empty())))
    _ = empty.popleft()
    assert_equal(len(empty), 0)


@fieldwise_init
struct Counted(Copyable, Movable):
    var value: Int
    var copies: ArcPointer[Int]
    var drops: ArcPointer[Int]

    def __init__(out self, *, copy: Self):
        self.value = copy.value
        self.copies = copy.copies
        self.drops = copy.drops
        self.copies[] += 1

    def __deinit__(deinit self):
        self.drops[] += 1


def test_exactly_one_copy_per_live_slot() raises:
    for cap in [1, 3, 17, 257]:
        var copies = ArcPointer(0)
        var drops = ArcPointer(0)
        var b = CircularBuffer[Counted](cap)
        for i in range(2 * cap):
            _ = b.appendleft(Counted(i, copies, drops))
        assert_equal(copies[], 0)
        assert_equal(drops[], cap)
        for i in range(cap // 2):
            _ = b.popleft()
            _ = b.append(Counted(i, copies, drops))
        _ = b.pop()
        var live = len(b)
        var snapshot = b.to_list()
        assert_equal(copies[], live)
        var clone = b.copy()
        assert_equal(copies[], 2 * live)
        assert_equal(clone.capacity(), cap)
        for i in range(live):
            assert_equal(clone[i].value, snapshot[i].value)
            assert_equal(clone[i].value, b[i].value)
        b.clear()
        _ = snapshot^
        _ = clone^
        assert_equal(drops[], 2 * cap + cap // 2 + 2 * live)


def test_enqueue_and_dequeue() raises:
    var q = CircularBuffer[Int](30)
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
    var q = CircularBuffer[Int](2)
    _ = q.enqueue(1)
    _ = q.enqueue(2)
    assert_equal(q.enqueue(3).value(), 1)
    assert_equal(q.dequeue(), 2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
