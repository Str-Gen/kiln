# Test-only scheduling follows the pinned Mojo 1.3 runtime tests.
# Both sides are bounded so even a serial worker pool can finish.
from std.runtime._asyncrt import create_task
from std.memory import ArcPointer
from lifetime_probe import LifetimeProbe
from datastructures import SPSCSender
from std.testing import TestSuite, assert_equal, assert_true, assert_false
from std.collections import Deque
from datastructures import spsc_queue


def test_contiguous_and_wrapped_prefixes() raises:
    for size in [1, 2, 3, 5, 16, 31, 64]:
        var tx, rx = spsc_queue[Int](size)
        var model = Deque[Int]()
        var s = UInt64(17717)
        var input = List[Int](length=83, fill=-9)
        var output = List[Int](length=83, fill=-8)
        for k in range(2003):
            s = s * 6364136223846793005 + 1442695040888963407
            var request = Int((s >> 26) % 81)
            if s >> 63 == 0:
                for i in range(request):
                    input[i + 1] = k * 83 + i
                var count = tx.push_many(input[1 : 1 + request])
                assert_equal(count, min(size - len(model), request))
                for i in range(count):
                    model.append(input[i + 1])
                assert_equal(input[0], -9)
            else:
                for i in range(len(output)):
                    output[i] = -8
                var count = rx.pop_many(output[1 : 1 + request])
                assert_equal(count, min(request, len(model)))
                for i in range(count):
                    assert_equal(output[i + 1], model.popleft())
                assert_equal(output[0], -8)
                for i in range(count + 1, len(output)):
                    assert_equal(output[i], -8)
            assert_equal(rx.readable(), len(model))
            assert_equal(tx.writable(), size - len(model))


def test_owned_copies_and_interleaved_scalar_calls() raises:
    var tx, rx = spsc_queue[List[Int]](3)
    var values: List[List[Int]] = [[1, 2], [], [3], [4]]
    assert_equal(tx.push_many(values), 3)
    values[0][0] = 42
    var a = rx.pop()
    assert_equal(a.value()[0], 1)
    assert_false(Bool(tx.push([9])))
    var outbuf: List[List[Int]] = [[0], [0], [0], [0]]
    assert_equal(rx.pop_many(outbuf), 3)
    var expected: List[List[Int]] = [[], [3], [9], [0]]
    assert_equal(outbuf, expected)
    assert_false(Bool(rx.pop()))


def test_distinct_worker_batches() raises:
    __async def send(mut sender: SPSCSender[Int]) -> Int:
        var sent = 0
        var batch = List[Int](length=17, fill=0)
        for _ in range(8191):
            for i in range(len(batch)):
                batch[i] = sent + i
            sent += sender.push_many(batch)
        return sent

    var tx, rx = spsc_queue[Int](43)
    var job = create_task(send(tx))
    var buffer = List[Int](length=23, fill=0)
    var count = 0
    var ordered = True
    for _ in range(8191):
        var got = rx.pop_many(buffer)
        for i in range(got):
            ordered = ordered and buffer[i] == count
            count += 1
    var sent = job.wait()
    while rx.readable():
        assert_equal(rx.pop().value(), count)
        count += 1
    assert_equal(count, sent)
    assert_true(ordered)


def _wrapped(
    d: ArcPointer[List[Int]], moves: ArcPointer[Int], sender_first: Bool
) raises:
    var tx, rx = spsc_queue[LifetimeProbe](4)
    for i in range(4):
        assert_false(Bool(tx.push(LifetimeProbe(i, d, moves))))
    var values = List[LifetimeProbe](capacity=4)
    for i in range(7, 11):
        values.append(LifetimeProbe(i, d, moves))
    assert_equal(rx.pop_many(values[:3]), 3)
    for i in range(3):
        assert_equal(values[i].id, i)
        assert_equal(d[][7 + i], 1)
        assert_equal(d[][i], 0)
    assert_equal(values[3].id, 10)
    for i in range(4, 7):
        assert_false(Bool(tx.push(LifetimeProbe(i, d, moves))))
    if sender_first:
        _ = tx^
        assert_equal(rx.readable(), 4)
        for i in range(3, 7):
            assert_equal(d[][i], 0)
        _ = rx^
    else:
        _ = rx^
        assert_equal(tx.writable(), 0)
        for i in range(3, 7):
            assert_equal(d[][i], 0)
        _ = tx^
    for i in range(3, 7):
        assert_equal(d[][i], 1)
    assert_equal(values[0].id, 0)


def test_last_handle_destroys_both_unread_runs() raises:
    for sender_first in [False, True]:
        var d = ArcPointer(List[Int](length=11, fill=0))
        var moves = ArcPointer(0)
        _wrapped(d, moves, sender_first)
        for count in d[]:
            assert_equal(count, 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
