"""Dynamic limits and ordered transfers against a Dict and a List."""
from std.testing import TestSuite, assert_equal, assert_raises, assert_false
from std.memory import ArcPointer
from datastructures import LRUCache
from lifetime_probe import LifetimeProbe


def test_limits() raises:
    var a = LRUCache[Int, Int](0)
    assert_equal(len(a.set_capacity(Int.max)), 0)
    assert_equal(a.capacity(), Int.max)
    for i in range(129):
        assert_false(a.put(i, i))
    _ = a.touch(10)
    var before = a.keys()
    for limit in [-1, Int.min]:
        with assert_raises():
            _ = a.set_capacity(limit)
        assert_equal(a.keys(), before)
        assert_equal(a.capacity(), Int.max)
    assert_equal(len(a.set_capacity(129)), 0)
    var gone = a.set_capacity(0)
    assert_equal(len(a), 0)
    assert_equal(len(gone), len(before))
    for i in range(len(before)):
        assert_equal(gone[i].key, before[i])
        assert_equal(gone[i].value, before[i])
    assert_equal(a.put(1, 7).value().value, 7)
    assert_equal(len(a.set_capacity(0)), 0)


def test_live_changes() raises:
    var limit = 5
    var a = LRUCache[Int, Int](limit)
    var q = List[Int]()
    var f = Dict[Int, Int]()
    for i in range(4096):
        var key = (i * 17 + i // 23) % 37
        if i % 13 == 0:
            limit = (i * 7 + i // 11) % 39
            var gone = a.set_capacity(limit)
            assert_equal(len(gone), max(0, len(q) - limit))
            for e in gone^:
                assert_equal(e.key, q.pop(0))
                assert_equal(e.value, f.pop(e.key))
        elif i % 7 == 0:
            assert_equal(a.touch(key), key in f)
            if key in f:
                _ = q.pop(q.index(key))
                q.append(key)
        else:
            var x = a.put(key, i)
            if key in f:
                _ = q.pop(q.index(key))
            q.append(key)
            f[key] = i
            if len(q) > limit:
                var oldest = q.pop(0)
                assert_equal(x.value().key, oldest)
                assert_equal(x.value().value, f.pop(oldest))
            else:
                assert_false(x)
        assert_equal(a.keys(), q)
        assert_equal(a.capacity(), limit)
        for k in q:
            assert_equal(a.peek(k), f[k])


def test_transfer() raises:
    var drops = ArcPointer(List[Int](length=65, fill=0))
    var moves = ArcPointer(0)
    var a = LRUCache[Int, LifetimeProbe](65)
    for i in range(65):
        _ = a.put(i, LifetimeProbe(i, drops, moves))
    var before = moves[]
    _ = a.set_capacity(Int.max)
    assert_equal(before, moves[])
    var gone = a.set_capacity(17)
    _ = a^
    for i in range(65):
        assert_equal(drops[][i], Int(i >= 48))
    assert_equal(len(gone), 48)
    _ = gone^
    assert_equal(drops[], List[Int](length=65, fill=1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
