from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import HandleHeap, StableHandle
from std.collections.binary_heap import BinaryHeap


def exercise[a: Int]() raises:
    var m = HandleHeap[Int, a]()
    var other = HandleHeap[Int, a]()
    var h = List[StableHandle]()
    var keys = List[Int]()
    var seed = UInt64(15)
    for i in range(1500):
        seed = seed * 6364136223846793005 + 1442695040888963407
        var k = Int(seed % 43)
        var j = Int((seed >> 32) % UInt64(max(1, len(h))))
        if len(h) == 0 or i % 5 < 2:
            h.append(m.push(k))
            keys.append(k)
        elif i % 5 < 4:
            m.update(h[j], k)
            keys[j] = k
        else:
            assert_equal(m.erase(h[j]), keys.pop(j))
            var stale = h.pop(j)
            with assert_raises():
                m.update(stale, 0)
        if len(h):
            var best = keys[0]
            for t in range(len(h)):
                assert_true(m.contains(h[t]))
                assert_equal(m._data[h[t]._index[]].key, keys[t])
                best = min(best, keys[t])
            assert_equal(m.peek(), best)
    var f = other.push(-1)
    with assert_raises():
        _ = m.erase(f)
    var q = BinaryHeap[Int]()
    for x in keys:
        q.push(-x)
    while len(q):
        assert_equal(m.pop(), -q.pop())
    for token in h:
        assert_false(m.contains(token))
    with assert_raises():
        _ = m.pop()
    with assert_raises():
        _ = m.peek()


def test_heap() raises:
    exercise[2]()
    exercise[4]()
    exercise[7]()


def test_textbook_names() raises:
    var heap = HandleHeap[Int]()
    var a = heap.insert(7)
    var b = heap.insert(9)
    var c = heap.insert(5)
    heap.decrease_key(b, 3)
    with assert_raises():
        heap.decrease_key(a, 8)
    assert_equal(heap.minimum(), 3)
    assert_equal(heap.delete(c), 5)
    with assert_raises():
        heap.decrease_key(c, 0)
    assert_equal(heap.extract_min(), 3)
    assert_equal(heap.extract_min(), 7)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
