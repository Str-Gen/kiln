"""Meld provenance, two-pass order and iterative teardown."""
from std.collections.binary_heap import BinaryHeap
from std.memory import ArcPointer
from std.testing import (
    TestSuite,
    assert_true,
    assert_false,
    assert_equal,
    assert_raises,
)
from datastructures import (
    AddressablePairingHeap,
    PairingHandle,
    PairingHeapError,
)
from lifetime_probe import LifetimeProbe


def _more(a: Int, b: Int) -> Bool:
    return a > b


def _earlier(a: LifetimeProbe, b: LifetimeProbe) -> Bool:
    return a.id < b.id


comptime Heap = AddressablePairingHeap[Int, _more]


def test_empty_and_reuse() raises:
    var a = Heap()
    var b = Heap()
    with assert_raises(error=PairingHeapError.empty):
        _ = a.peek()
    with assert_raises(error=PairingHeapError.empty):
        _ = a.top_handle()
    with assert_raises(error=PairingHeapError.empty):
        _ = a.pop()
    var key = b.push(5)
    a.meld(b)
    a.meld(b)
    assert_true(a.contains(key))
    assert_false(b.contains(key))
    var fresh = b.push(5)
    assert_false(b.contains(key))
    assert_false(a.contains(fresh))
    b.meld(a)
    var c = b^
    var top = c.top_handle()
    assert_true(c.contains(key) and c.contains(fresh))
    assert_equal(c.pop(), 5)
    assert_false(c.contains(top))
    assert_true(c.contains(key) != c.contains(fresh))
    assert_equal(c.pop(), 5)
    assert_false(c.contains(key) or c.contains(fresh))


def _value(x: Int) -> Int:
    return x


def test_balanced_merges_and_binary_heap() raises:
    var queues = List[Heap]()
    var keys = List[PairingHandle[Int]]()
    var std = BinaryHeap[Int]()
    for i in range(256):
        queues.append(Heap())
        for j in range(7):
            var x = (29 * i + 13 * j) % 31
            keys.append(queues[i].push(x))
            std.push(x)
    var step = 1
    while step < len(queues):
        for i in range(0, len(queues), step * 2):
            var b = Heap()
            swap(b, queues[i + step])
            queues[i].meld(b)
            assert_equal(len(b), 0)
            for k in range(i * 7, (i + 2 * step) * 7):
                assert_true(queues[i].contains(keys[k]))
                assert_false(b.contains(keys[k]))
        step *= 2
    for i in range(len(keys)):
        var expected = (29 * (i // 7) + 13 * (i % 7)) % 31
        assert_equal(queues[0].read(keys[i], _value), expected)
        with assert_raises(error=PairingHeapError.foreign):
            _ = queues[1].read(keys[i], _value)
    while len(std):
        assert_equal(len(queues[0]), len(std))
        assert_equal(queues[0].peek(), std.peek())
        var top = queues[0].top_handle()
        assert_equal(queues[0].pop(), std.pop())
        assert_false(queues[0].contains(top))
    for k in keys:
        assert_false(queues[0].contains(k))


def test_no_meld_payload_moves() raises:
    comptime Jobs = AddressablePairingHeap[LifetimeProbe, _earlier]
    var drops = ArcPointer(List[Int](length=257, fill=0))
    var moves = ArcPointer(0)
    var keys = List[PairingHandle[LifetimeProbe]]()
    var a = Jobs()
    var b = Jobs()
    for i in range(257):
        if i % 2:
            keys.append(a.push(LifetimeProbe(i, drops, moves)))
        else:
            keys.append(b.push(LifetimeProbe(i, drops, moves)))
    moves[] = 0
    a.meld(b)
    assert_equal(moves[], 0)
    for i in range(100):
        assert_equal(a.peek().id, i)
        assert_equal(a.pop().id, i)
        assert_false(a.contains(keys[i]))
    _ = a^
    for i in range(257):
        assert_equal(drops[][i], 1)
        assert_false(b.contains(keys[i]))


def test_deep_and_wide_drop() raises:
    for direction in [-1, 1]:
        var queue = Heap()
        for i in range(32768):
            _ = queue.push(direction * i)
        assert_equal(len(queue), 32768)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
