from std.hash import Hasher
from std.memory import ArcPointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import LRUCache
from lifetime_probe import LifetimeProbe


def test_pilot() raises:
    with assert_raises():
        _ = LRUCache[Int, Int](-1)
    var c = LRUCache[String, List[Int]](2)
    assert_equal(c.capacity(), 2)
    assert_false(c.put("A", [1]))
    assert_false(c.put("B", [2]))
    var snapshot = c.get("A")
    snapshot.value()[0] = 7
    assert_false(c.get("missing"))
    assert_false(c.touch("missing"))
    with assert_raises():
        _ = c.peek("missing")
    assert_equal(c.peek("B")[0], 2)
    assert_equal(c.keys(), [String("B"), String("A")])
    var gone = c.put("C", [3])
    assert_equal(gone.value().key, "B")
    assert_equal(gone.value().value, [2])
    assert_equal(c.peek("A")[0], 1)
    assert_true(c.touch("A"))
    assert_equal(c.keys(), [String("C"), String("A")])


def test_all_short_traces() raises:
    # Every length-five word in three inserts/updates and three reads.
    for cap in range(4):
        for code in range(7776):
            var c = LRUCache[Int, Int](cap)
            var order = List[Int]()
            var model = Dict[Int, Int]()
            var rest = code
            for i in range(5):
                var op = rest % 6
                rest //= 6
                var key = op % 3
                if op < 3:
                    var evicted = c.put(key, i)
                    model[key] = i
                    assert_equal(Bool(evicted), len(model) > cap)
                    if len(model) > cap:
                        var victim = order.pop(0) if cap else key
                        assert_equal(evicted.value().key, victim)
                        assert_equal(evicted.value().value, model.pop(victim))
                else:
                    var actual = c.get(key)
                    assert_equal(Bool(actual), key in model)
                    if key in model:
                        assert_equal(actual.value(), model[key])
                if key in model:
                    for j in range(len(order)):
                        if order[j] == key:
                            _ = order.pop(j)
                            break
                    order.append(key)
                assert_equal(c.keys(), order)
                assert_equal(len(c), len(model))
                for k in order:
                    assert_equal(c.peek(k), model[k])


def _exercise(dead: ArcPointer[List[Int]], moves: ArcPointer[Int]) raises:
    var empty = LRUCache[Int, LifetimeProbe](0)
    var returned = empty.put(1, LifetimeProbe(0, dead, moves))
    assert_equal(len(empty), 0)
    assert_equal(returned.value().value.id, 0)
    var c = LRUCache[Int, LifetimeProbe](64)
    for i in range(1, 65):
        _ = c.put(i, LifetimeProbe(i, dead, moves))
    var before = moves[]
    for _ in range(10):
        for k in range(1, 65):
            assert_true(c.touch(k))
            assert_equal(c.peek(k).id, k)
    assert_equal(moves[], before)
    assert_false(c.put(1, LifetimeProbe(65, dead, moves)))
    assert_equal(dead[][1], 1)
    var moved = c^
    var e = moved.put(66, LifetimeProbe(66, dead, moves))
    assert_equal(dead[][2], 0)
    assert_equal(e.value().value.id, 2)
    for i in range(67, 1024):
        var v = moved.put(i, LifetimeProbe(i, dead, moves))
        assert_true(v)
    assert_equal(len(moved._order._slots), 65)
    assert_equal(len(moved._order._free), 1)


def test_move_only() raises:
    var dead = ArcPointer(List[Int](length=1024, fill=0))
    _exercise(dead, ArcPointer(0))
    for n in dead[]:
        assert_equal(n, 1)


@fieldwise_init
struct _Alias(Copyable, Equatable, Hashable, Movable):
    var id: Int
    var tag: Int

    def __eq__(self, other: Self) -> Bool:
        return self.id == other.id

    def __hash__(self, mut hasher: Some[Hasher]):
        Int(0).__hash__(hasher)


def test_same_hash_and_equal_keys() raises:
    var c = LRUCache[_Alias, Int](31)
    for i in range(31):
        _ = c.put(_Alias(i, i), i)
    for i in range(31):
        assert_false(c.put(_Alias(i, -1), 2 * i))
    for i in range(1000):
        var old = c.put(_Alias(i + 31, i + 31), i)
        assert_equal(old.value().key.tag, i)
        assert_equal(old.value().value, 2 * i if i < 31 else i - 31)
        assert_equal(c.peek(_Alias(i + 31, 0)), i)
        assert_false(c.touch(_Alias(i, 0)))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
