from std.collections import Span, Deque
from std.testing import TestSuite, assert_equal, assert_raises, assert_false
from datastructures import IntrusiveQueue, QueueNode, HookError


def test_queue_edits() raises:
    var records = List[QueueNode[Int]]()
    for i in range(33):
        records.append(QueueNode(i * 3))
    var q = IntrusiveQueue(Span(records))
    var model = List[Int]()
    var state = UInt64(15)
    for _ in range(10001):
        state = state * 6364136223846793005 + 1442695040888963407
        var i = Int((state >> 16) % 33)
        var op = Int((state >> 32) % 10)
        if op < 6:
            if i in model:
                with assert_raises[HookError]():
                    q.push_back(i)
            elif op < 2:
                q.push_front(i)
                model.insert(0, i)
            else:
                q.push_back(i)
                model.append(i)
        elif op == 6 and model:
            var at = Int(state % UInt64(len(model)))
            var removed = q.erase_after(model[at])
            if at + 1 < len(model):
                assert_equal(removed.value(), model.pop(at + 1))
            else:
                assert_false(removed)
        elif op == 7 and state % 31 == 0:
            q.clear()
            model.clear()
        elif model:
            assert_equal(q.pop_front().value(), model.pop(0))
        else:
            assert_false(q.pop_front())
        assert_equal(len(q), len(model))
        if model:
            assert_equal(q.last().value(), model[len(model) - 1])
        else:
            assert_false(q.last())
        var pos = q.first()
        for x in model:
            assert_equal(pos.value(), x)
            assert_equal(q.value(x), 3 * x)
            pos = q.after(x)
        assert_false(pos)


def test_singleton_tail_and_drop() raises:
    var records = [QueueNode(3), QueueNode(9)]
    var q = IntrusiveQueue(Span(records))
    q.push_back(1)
    with assert_raises[HookError]():
        _ = q.erase_after(0)
    with assert_raises[HookError]():
        q.push_back(-1)
    var moved = q^
    moved.push_front(0)
    assert_equal(moved.erase_after(0).value(), 1)
    assert_equal(moved.last().value(), 0)
    moved.value(0) = 8
    moved.push_back(1)
    moved.clear()
    assert_false(moved.first())
    moved.push_front(0)
    assert_equal(moved.last().value(), 0)
    assert_equal(records[0].value, 8)
    for i in range(len(records)):
        assert_false(records[i].linked())


def test_empty_and_overlapping_lease() raises:
    var empty = List[QueueNode[Int]]()
    var q = IntrusiveQueue(Span(empty))
    assert_false(q.first())
    assert_false(q.pop_front())
    with assert_raises[HookError]():
        q.push_back(0)
    var rows = [QueueNode(4), QueueNode(5)]
    var all_rows = Span(rows)
    var a = IntrusiveQueue(all_rows[1:])
    with assert_raises[HookError]():
        _ = IntrusiveQueue(all_rows)
    a.push_back(0)
    assert_equal(a.value(0), 5)
    var b = IntrusiveQueue(all_rows)
    assert_equal(len(b), 0)


def test_queue_agrees_with_deque() raises:
    var rows = List[QueueNode[Int]]()
    for i in range(1025):
        rows.append(QueueNode(i))
    var queue = IntrusiveQueue(Span(rows))
    var direct = Deque[Int]()
    for i in range(1025):
        if i % 2:
            queue.push_front(i)
            direct.appendleft(i)
        else:
            queue.push_back(i)
            direct.append(i)
    for _ in range(1025):
        assert_equal(queue.pop_front().value(), direct.popleft())
    assert_false(queue.last())


def test_enqueue_and_dequeue() raises:
    var records = List[QueueNode[Int]]()
    for i in range(5):
        records.append(QueueNode(i))
    var q = IntrusiveQueue(Span(records))
    assert_false(q.dequeue())
    for round in range(4):
        for i in range(5):
            q.enqueue((i * 2 + round) % 5)
        with assert_raises[HookError]():
            q.enqueue(0)
        for i in range(5):
            assert_equal(q.dequeue().value(), (i * 2 + round) % 5)
        assert_equal(len(q), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
