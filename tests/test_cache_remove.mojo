"""Erase through equivalent probes, then reuse the vacated slots."""
from std.hash import Hasher
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_false
from datastructures import LRUCache, WeightedLRUCache
from lifetime_probe import LifetimeProbe


@fieldwise_init
struct _Key(Copyable, Equatable, Hashable, Movable):
    var id: Int
    var tag: Int

    def __eq__(self, other: Self) -> Bool:
        return self.id == other.id

    def __hash__(self, mut hasher: Some[Hasher]):
        Int(0).__hash__(hasher)


def test_models() raises:
    var a = LRUCache[Int, Int](64)
    var b = WeightedLRUCache[Int, Int](4096)
    var model = Dict[Int, Int]()
    var order = List[Int]()
    var weight = 0
    for i in range(4096):
        var k = (i * 17 + i // 23) % 64
        if i % 7 < 4:
            if k in model:
                _ = order.pop(order.index(k))
            else:
                weight += k
            order.append(k)
            model[k] = i
            _ = a.put(k, i)
            _ = b.put(k, i, UInt64(k))
        else:
            var x = a.remove(k)
            var y = b.remove(k)
            if k in model:
                assert_equal(x.value().key, k)
                assert_equal(y.value().key, k)
                assert_equal(x.value().value, model[k])
                assert_equal(y.value().value, model.pop(k))
                assert_equal(y.value().weight, UInt64(k))
                _ = order.pop(order.index(k))
                weight -= k
            else:
                assert_false(x)
                assert_false(y)
        assert_equal(a.keys(), order)
        assert_equal(b.keys(), order)
        assert_equal(b.weight(), UInt64(weight))


def test_representatives() raises:
    var a = LRUCache[_Key, Int](33)
    var b = WeightedLRUCache[_Key, Int](0)
    for i in range(33):
        _ = a.put(_Key(i, i + 100), i)
        _ = b.put(_Key(i, i + 100), i, 0)
    for i in range(33):
        var j = (i * 17) % 33
        assert_equal(a.remove(_Key(j, 0)).value().key.tag, j + 100)
        assert_equal(b.remove(_Key(j, 0)).value().key.tag, j + 100)
    assert_false(a.remove(_Key(0, 0)))
    assert_false(b.remove(_Key(0, 0)))


def test_transfer() raises:
    var drops = ArcPointer(List[Int](length=3, fill=0))
    var moves = ArcPointer(0)
    var a = LRUCache[Int, LifetimeProbe](1)
    var b = WeightedLRUCache[Int, LifetimeProbe](UInt64.max)
    _ = a.put(1, LifetimeProbe(0, drops, moves))
    _ = b.put(1, LifetimeProbe(1, drops, moves), UInt64.max)
    var x = a.remove(1)
    var y = b.remove(1)
    assert_equal(b.weight(), 0)
    _ = b.put(1, LifetimeProbe(2, drops, moves), 1)
    _ = b^
    assert_equal(drops[][0], 0)
    assert_equal(drops[][1], 0)
    assert_equal(drops[][2], 1)
    assert_equal(y.value().weight, UInt64.max)
    _ = x^
    _ = y^
    assert_equal(drops[], List[Int](length=3, fill=1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
