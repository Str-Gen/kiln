from std.memory import ArcPointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import SlotArena, SlotKey
from lifetime_probe import LifetimeProbe


def _audit(a: SlotArena[Int], keys: List[SlotKey], live: Dict[Int, Int]) raises:
    assert_equal(len(a), len(live))
    var seen = List[Bool](length=a.slot_count(), fill=False)
    for i in range(len(keys)):
        assert_equal(a.contains(keys[i]), i in live)
        if i in live:
            assert_equal(a[keys[i]], live[i])
            assert_false(seen[keys[i]._slot])
            seen[keys[i]._slot] = True
    var p = a._free
    while p != -1:
        assert_true(0 <= p and p < len(seen))
        assert_false(seen[p])
        seen[p] = True
        assert_false(Bool(a._slots[p].value))
        p = a._slots[p].next
    for bit in seen:
        assert_true(bit)


def test_live_id_model_and_chain() raises:
    var a = SlotArena[Int]()
    var live = Dict[Int, Int]()
    var keys = List[SlotKey]()
    var active = List[Int]()
    var seed = UInt64(8901)
    var peak = 0
    _audit(a, keys, live)
    for i in range(1536):
        seed = seed * 6364136223846793005 + 1442695040888963407
        if not active or seed >> 61 < 5:
            var id = len(keys)
            keys.append(a.insert(i))
            active.append(id)
            live[id] = i
        else:
            var j = Int((seed >> 32) % UInt64(len(active)))
            var id = active.pop(j)
            assert_equal(a.remove(keys[id]), live.pop(id))
            with assert_raises():
                _ = a.remove(keys[id])
        if active and i % 7 == 0:
            var id = active[0]
            a[keys[id]] += 1
            live[id] += 1
        peak = max(peak, len(live))
        assert_equal(a.slot_count(), peak)
        _audit(a, keys, live)


def test_exhaustion_never_revalidates() raises:
    var a = SlotArena[Int, 2]()
    var old = List[SlotKey]()
    for i in range(99):
        var key = a.insert(i)
        assert_equal(key._slot, i // 3)
        assert_equal(key._generation, i % 3)
        assert_true(a.contains(key))
        for stale in old:
            assert_false(a.contains(stale))
            assert_true(stale != key)
        assert_equal(a.remove(key), i)
        assert_false(a.contains(key))
        old.append(key^)
        assert_equal(a.retired_count(), (i + 1) // 3)
    assert_equal(a._free, -1)
    var b = SlotArena[Int, 0]()
    for i in range(10):
        var k = b.insert(0)
        assert_equal(b.remove(k), 0)
        assert_equal(b.retired_count(), i + 1)


def test_foreign_rejected_move_survives() raises:
    var a = SlotArena[String]()
    var b = SlotArena[String]()
    var k = a.insert("alpha")
    var other = b.insert("beta")
    assert_true(k != other)
    var moved = a^
    assert_true(moved.contains(k.copy()))
    assert_false(b.contains(k))
    with assert_raises():
        _ = b.remove(k)
    with assert_raises():
        moved[other] = "bad"
    for i in [Int.min, -1, 1, Int.max]:
        var bad = k.copy()
        bad._slot = i
        assert_false(moved.contains(bad))
        with assert_raises():
            _ = moved[bad]
    assert_equal(moved[k], String("alpha"))
    assert_equal(b[other], String("beta"))
    _ = moved^
    for _ in range(128):
        var fresh = SlotArena[Int]()
        _ = fresh.insert(1)
        assert_false(fresh.contains(k))


def test_move_only_reuse_and_destruction() raises:
    var d = ArcPointer(List[Int](length=1024, fill=0))
    var m = ArcPointer(0)
    var a = SlotArena[LifetimeProbe]()
    var keys = List[SlotKey]()
    for i in range(512):
        keys.append(a.insert(LifetimeProbe(i, d, m)))
    for i in range(512):
        var payload = a.remove(keys[i])
        assert_equal(payload.id, i)
        assert_equal(d[][i], 0)
        _ = payload^
        assert_equal(d[][i], 1)
        var fresh = a.insert(LifetimeProbe(i + 512, d, m))
        assert_false(a.contains(keys[i]))
        assert_equal(a[fresh].id, i + 512)
    assert_equal(a.slot_count(), 512)
    _ = a^
    for i in range(1024):
        assert_equal(d[][i], 1)
    assert_equal(len(keys), 512)


def test_machine_limit_does_not_wrap() raises:
    var a = SlotArena[Int]()
    var old = a.insert(14)
    var other = a.insert(25)
    a._slots[0].generation = Int.max - 1
    var late = a._key(0)
    assert_equal(a.remove(late), 14)
    var last = a.insert(36)
    assert_equal(last._generation, Int.max)
    assert_equal(a.remove(other), 25)
    assert_equal(a.remove(last), 36)
    var fresh = a.insert(47)
    assert_equal(fresh._slot, 1)
    assert_equal(a.retired_count(), 1)
    assert_false(a.contains(old))
    assert_false(a.contains(late))
    assert_false(a.contains(last))
    assert_false(a.contains(other))
    assert_equal(a[fresh], 47)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
