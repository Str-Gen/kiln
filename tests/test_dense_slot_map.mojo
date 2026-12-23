from std.memory import ArcPointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import DenseSlotMap, SlotKey, SlotArena
from lifetime_probe import LifetimeProbe


def _check(
    t: DenseSlotMap[Int],
    keys: List[SlotKey],
    rows: List[Int],
    by_id: Dict[Int, Int],
) raises:
    assert_equal(len(t), len(rows))
    assert_equal(len(t.values()), len(rows))
    assert_equal(len(t._slots), len(rows))
    assert_equal(len(t._locations), len(rows))
    for j in range(len(rows)):
        var id = rows[j]
        assert_true(t.key_at(j) == keys[id])
        assert_true(t.contains(keys[id]))
        assert_equal(t.index(keys[id]), j)
        assert_equal(t.values()[j], by_id[id])
        assert_equal(t[keys[id]], by_id[id])
    for id in range(len(keys)):
        assert_equal(t.contains(keys[id]), id in by_id)


def _order(order: List[Int]) raises:
    var t = DenseSlotMap[Int]()
    var rows = List[Int]()
    var keys = List[SlotKey]()
    var live = Dict[Int, Int]()
    for i in range(len(order)):
        rows.append(i)
        keys.append(t.insert(i * 3))
        live[i] = i * 3
    _check(t, keys, rows, live)
    for id in order:
        var j = 0
        while rows[j] != id:
            j += 1
        rows[j] = rows[len(rows) - 1]
        _ = rows.pop()
        assert_equal(t.remove(keys[id]), live.pop(id))
        _check(t, keys, rows, live)


def test_all_removal_orders() raises:
    for code in range(5040):
        var left: List[Int] = [0, 1, 2, 3, 4, 5, 6]
        var x = code
        var order = List[Int]()
        for n in range(7, 0, -1):
            order.append(left.pop(x % n))
            x //= n
        _order(order)


def test_mixed_reuse_and_updates() raises:
    var t = DenseSlotMap[Int]()
    var keys = List[SlotKey]()
    var live = Dict[Int, Int]()
    var rows = List[Int]()
    var seed = UInt64(9001)
    for i in range(1024):
        seed = seed * 6364136223846793005 + 1442695040888963407
        if not rows or seed >> 61 < 5:
            var id = len(keys)
            keys.append(t.insert(i))
            live[id] = i
            rows.append(id)
        else:
            var j = Int((seed >> 32) % UInt64(len(rows)))
            var id = rows[j]
            rows[j] = rows[len(rows) - 1]
            _ = rows.pop()
            assert_equal(t.remove(keys[id]), live.pop(id))
            with assert_raises():
                _ = t.index(keys[id])
        if rows and i % 3 == 0:
            var id = rows[0]
            t[keys[id]] += 1
            live[id] += 1
        _check(t, keys, rows, live)


def test_rejection_and_move() raises:
    var t = DenseSlotMap[String]()
    var a = SlotArena[String]()
    var k = a.insert("other")
    with assert_raises():
        _ = t.key_at(0)
    var old = t.insert("old")
    _ = t.remove(old)
    var cur = t.insert("current")
    var moved = t^
    for i in [Int.min, -1, 1, Int.max]:
        with assert_raises():
            _ = moved.key_at(i)
    for bad in [old.copy(), k.copy()]:
        with assert_raises():
            _ = moved.remove(bad)
        with assert_raises():
            moved[bad] = "bad"
        assert_false(moved.contains(bad))
    assert_equal(len(moved), 1)
    assert_equal(moved[cur], String("current"))
    assert_equal(moved.values()[0], String("current"))


def test_move_only_payloads() raises:
    var d = ArcPointer(List[Int](length=257, fill=0))
    var m = ArcPointer(0)
    var t = DenseSlotMap[LifetimeProbe]()
    var keys = List[SlotKey]()
    for i in range(257):
        keys.append(t.insert(LifetimeProbe(i, d, m)))
    for i in range(0, 257, 2):
        var payload = t.remove(keys[i])
        assert_equal(payload.id, i)
        assert_equal(d[][i], 0)
        _ = payload^
        assert_equal(d[][i], 1)
    for i in range(1, 257, 2):
        assert_equal(t[keys[i]].id, i)
    _ = t^
    for n in d[]:
        assert_equal(n, 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
