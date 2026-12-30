"""Drain promoted heads, including zero and maximal charges."""
from std.testing import TestSuite, assert_equal, assert_false
from std.memory import ArcPointer
from datastructures import LRUCache, WeightedLRUCache
from lifetime_probe import LifetimeProbe


def test_promotion() raises:
    for n in range(66):
        var a = LRUCache[Int, Int](n)
        var b = WeightedLRUCache[Int, Int](UInt64.max)
        var q = List[Int]()
        var weight = 0
        for i in range(n):
            _ = a.put(i, 3 * i)
            _ = b.put(i, 3 * i, UInt64(i % 5))
            weight += i % 5
            q.append(i)
        for i in range(0, n, 3):
            _ = a.touch(i)
            _ = b.touch(i)
            _ = q.pop(q.index(i))
            q.append(i)
        while len(q):
            var k = q.pop(0)
            var x = a.pop_lru()
            var y = b.pop_lru()
            assert_equal(x.value().key, k)
            assert_equal(x.value().value, 3 * k)
            assert_equal(y.value().key, k)
            assert_equal(y.value().value, 3 * k)
            assert_equal(y.value().weight, UInt64(k % 5))
            weight -= k % 5
            assert_equal(b.weight(), UInt64(weight))
            assert_equal(a.keys(), q)
            assert_equal(b.keys(), q)
        assert_false(a.pop_lru())
        assert_false(b.pop_lru())
        assert_equal(a.capacity(), n)
        assert_equal(b.budget(), UInt64.max)


def test_max_with_zeroes() raises:
    var b = WeightedLRUCache[Int, Int](UInt64.max)
    _ = b.put(1, 1, 0)
    _ = b.put(2, 2, UInt64.max)
    _ = b.put(3, 3, 0)
    assert_equal(b.pop_lru().value().key, 1)
    assert_equal(b.weight(), UInt64.max)
    assert_equal(b.pop_lru().value().key, 2)
    assert_equal(b.weight(), 0)
    assert_equal(b.pop_lru().value().key, 3)
    assert_false(b.pop_lru())


def test_held_while_reusing() raises:
    var drops = ArcPointer(List[Int](length=32, fill=0))
    var moves = ArcPointer(0)
    var a = LRUCache[Int, LifetimeProbe](1)
    var b = WeightedLRUCache[Int, LifetimeProbe](0)
    for k in range(16):
        _ = a.put(k, LifetimeProbe(k, drops, moves))
        _ = b.put(k, LifetimeProbe(k + 16, drops, moves), 0)
        var x = a.pop_lru()
        var y = b.pop_lru()
        assert_equal(drops[][k], 0)
        assert_equal(drops[][k + 16], 0)
        assert_equal(x.value().key, k)
        assert_equal(y.value().key, k)
    assert_equal(drops[], List[Int](length=32, fill=1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
