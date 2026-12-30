from std.testing import assert_equal, assert_raises, TestSuite
from datastructures import PriorityQueue, BoundedQueue


def smaller(a: Int, b: Int) -> Bool:
    return a < b


def larger(a: Int, b: Int) -> Bool:
    return a > b


def heap_trace[before: def(Int, Int) thin -> Bool]() raises:
    var queue = PriorityQueue[Int, before]()
    var model = List[Int]()
    var state = UInt64(20260930)
    for step in range(2000):
        state = state * 6364136223846793005 + 1442695040888963407
        if step % 127 == 0:
            queue.clear()
            model.clear()
        elif len(model) == 0 or state % 3 != 0:
            var value = Int((state >> 32) % 31) - 15
            queue.push(value)
            model.append(value)
        else:
            var best = 0
            for i in range(1, len(model)):
                if before(model[i], model[best]):
                    best = i
            assert_equal(queue.peek(), model[best])
            assert_equal(queue.pop(), model.pop(best))
        assert_equal(len(queue), len(model))
    var copy = queue.copy()
    queue.clear()
    while len(model):
        var best = 0
        for i in range(1, len(model)):
            if before(model[i], model[best]):
                best = i
        assert_equal(copy.pop(), model.pop(best))
    with assert_raises():
        _ = copy.pop()
    with assert_raises():
        _ = copy.peek()


def test_heap_models() raises:
    heap_trace[smaller]()
    heap_trace[larger]()


@fieldwise_init
struct Job(Copyable, Movable):
    var priority: Int
    var payload: List[Int]


def urgent(a: Job, b: Job) -> Bool:
    return a.priority < b.priority


def test_noncomparable_owned_payload() raises:
    var queue = PriorityQueue[Job, urgent]()
    queue.push(Job(2, [2]))
    queue.push(Job(1, [1]))
    queue.push(Job(1, [3]))
    var first = queue.peek()
    first.payload.append(99)
    assert_equal(len(queue.peek().payload), 1)
    var copy = queue.copy()
    queue.clear()
    var a = copy.pop()
    var b = copy.pop()
    assert_equal(a.priority, 1)
    assert_equal(b.priority, 1)
    assert_equal(a.payload[0] + b.payload[0], 4)
    assert_equal(copy.pop().priority, 2)


def test_bounded_fifo_model() raises:
    for capacity in [0, 1, 2, 3, 7, 8, 9, 31, 32, 33]:
        var queue = BoundedQueue[Int](capacity)
        var model = List[Int]()
        var state = UInt64(123)
        for step in range(1000):
            state = state * 6364136223846793005 + 1442695040888963407
            if step % 101 == 0:
                queue.clear()
                model.clear()
            elif state % 3 != 0:
                if len(model) == capacity:
                    with assert_raises():
                        queue.push(step)
                else:
                    queue.push(step)
                    model.append(step)
            elif len(model):
                assert_equal(queue.peek(), model[0])
                assert_equal(queue.pop(), model.pop(0))
            else:
                with assert_raises():
                    _ = queue.pop()
                with assert_raises():
                    _ = queue.peek()
            assert_equal(queue.capacity(), capacity)
            assert_equal(len(queue), len(model))
            assert_equal(queue.is_full(), len(model) == capacity)
        var copy = queue.copy()
        queue.clear()
        for value in model:
            assert_equal(copy.pop(), value)
        assert_equal(len(copy), 0)
    with assert_raises():
        _ = BoundedQueue[Int](-1)
    with assert_raises():
        _ = BoundedQueue[Int]((1 << 62) - 1)


def test_bounded_owned_values() raises:
    var queue = BoundedQueue[List[Int]](1)
    var value: List[Int] = [1]
    queue.push(value)
    value[0] = 9
    with assert_raises():
        queue.push(value)
    assert_equal(value[0], 9)
    var copy = queue.copy()
    var top = queue.peek()
    top[0] = 8
    assert_equal(queue.pop()[0], 1)
    assert_equal(copy.pop()[0], 1)
    queue.push(value)
    queue.clear()
    queue.push(value)
    assert_equal(queue.pop()[0], 9)


def test_read_only_peeks() raises:
    var priority = PriorityQueue[Job, urgent]()
    with assert_raises():
        _ = priority.peek_ref()
    priority.push(Job(3, [3, 4]))
    ref job = priority.peek_ref()
    assert_equal(job.payload[1], 4)
    priority.push(Job(1, [1]))
    assert_equal(priority.peek_ref().payload[0], 1)

    var fifo = BoundedQueue[String](2)
    with assert_raises():
        _ = fifo.peek_ref()
    fifo.push(String("a"))
    fifo.push(String("bb"))
    ref oldest = fifo.peek_ref()
    assert_equal(oldest, "a")
    assert_equal(fifo.pop(), "a")
    assert_equal(fifo.peek_ref(), "bb")


def test_enqueue_and_dequeue() raises:
    var q = BoundedQueue[Int](30)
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


def test_enqueue_full_queue_raises() raises:
    var q = BoundedQueue[Int](2)
    q.enqueue(1)
    q.enqueue(2)
    with assert_raises():
        q.enqueue(3)
    assert_equal(q.dequeue(), 1)
    assert_equal(q.dequeue(), 2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
