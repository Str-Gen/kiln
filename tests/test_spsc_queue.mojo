# Test-only scheduling follows the pinned Mojo 1.3 runtime tests.
# Both sides are bounded so even a serial worker pool can finish.
from std.runtime._asyncrt import create_task
from datastructures import SPSCSender
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from std.memory import ArcPointer
from std.collections import Deque
from datastructures import spsc_queue, HandoffError
from lifetime_probe import LifetimeProbe


def test_sequential_trace_against_deque() raises:
    for size in [1, 2, 3, 7, 16, 31, 128]:
        var tx, rx = spsc_queue[Int](size)
        var model = Deque[Int]()
        assert_equal(tx.capacity(), size)
        assert_equal(rx.capacity(), size)
        var s = UInt64(20261227)
        for i in range(10007):
            s = s * 6364136223846793005 + 1442695040888963407
            if (s >> 61) < 5:
                var rejected = tx.push(i)
                if len(model) == size:
                    assert_equal(rejected.value(), i)
                else:
                    assert_false(Bool(rejected))
                    model.append(i)
            else:
                var item = rx.pop()
                assert_equal(Bool(item), len(model) > 0)
                if item:
                    assert_equal(item.value(), model.popleft())
            assert_equal(tx.writable(), size - len(model))
            assert_equal(rx.readable(), len(model))


def _lifetime(d: ArcPointer[List[Int]], moves: ArcPointer[Int]) raises:
    var tx, rx = spsc_queue[LifetimeProbe](1)
    assert_false(Bool(tx.push(LifetimeProbe(0, d, moves))))
    var back = tx.push(LifetimeProbe(1, d, moves))
    assert_true(Bool(back))
    assert_equal(back.value().id, 1)
    assert_equal(d[][1], 0)
    var value = rx.pop()
    assert_equal(value.value().id, 0)
    assert_false(Bool(tx.push(back.take())))
    _ = rx^
    assert_true(Bool(tx.push(LifetimeProbe(2, d, moves))))


def test_move_only_rejection_and_final_release() raises:
    var d = ArcPointer(List[Int](length=3, fill=0))
    var moves = ArcPointer(0)
    _lifetime(d, moves)
    for count in d[]:
        assert_equal(count, 1)


def test_capacity_checks() raises:
    for n in [-1, 0, Int.max]:
        with assert_raises(error=HandoffError.invalid_capacity):
            _ = spsc_queue[Int](n)


def test_two_workers_preserve_accepted_order() raises:
    __async def send(mut sender: SPSCSender[Int]) -> Int:
        var sent = 0
        for _ in range(50003):
            if not sender.push(sent):
                sent += 1
        return sent

    var tx, rx = spsc_queue[Int](37)
    var job = create_task(send(tx))
    var count = 0
    var ordered = True
    for _ in range(50003):
        var value = rx.pop()
        if value:
            ordered = ordered and value.value() == count
            count += 1
    var sent = job.wait()
    while rx.readable():
        assert_equal(rx.pop().value(), count)
        count += 1
    assert_true(ordered)
    assert_equal(count, sent)
    assert_true(sent >= 37)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
