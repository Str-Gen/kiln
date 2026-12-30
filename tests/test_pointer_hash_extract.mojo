"""Check tombstone chains, representative identity and ownership after drop."""

from std.memory import OwnedPointer, ArcPointer, Pointer
from std.testing import TestSuite, assert_equal, assert_false, assert_true
from datastructures import HashMap, PointerHashMap
from hash_batch_model import collide, spread, Key
from lifetime_probe import LifetimeProbe


def _toggle[h: def(Int) thin -> UInt64, w: Int]() raises:
    var table = PointerHashMap[Int, Int, h, w]()
    var model = Dict[Int, Int]()
    var addresses = List[Int](length=257, fill=0)
    var state = UInt32(20261230)
    for i in range(4096):
        state = state * 1664525 + 1013904223
        var k = Int(state >> 8) % 257
        var cap = table.capacity()
        var hit = k in model
        if i % 2:
            var got = table.extract(k)
            assert_equal(Bool(got), hit)
            if got:
                var ptr = got.take()
                assert_equal(ptr[], model.pop(k))
                assert_equal(Int(ptr.ptr()), addresses[k])
        else:
            var entry = table.extract_entry(k)
            assert_equal(Bool(entry), hit)
            if entry:
                var row = entry.take()
                assert_equal(row.key, k)
                assert_equal(row.value[], model.pop(k))
                assert_equal(Int(row.value.ptr()), addresses[k])
        assert_equal(table.capacity(), cap)
        assert_false(k in table)
        if not hit:
            var owner = OwnedPointer(i)
            addresses[k] = Int(owner.ptr())
            assert_false(table.insert(k, owner^))
            model[k] = i
        assert_equal(len(table), len(model))
        if i % 127 == 0:
            for j in model:
                assert_equal(table[j], model[j])
                assert_equal(Int(Pointer(to=table[j])), addresses[j])
    var keys = table.keys()
    for k in keys:
        assert_equal(table.extract(k).value()[], model.pop(k))
    assert_equal(len(model), 0)
    assert_equal(len(table), 0)


def test_tombstones_and_reuse() raises:
    comptime for w in [1, 8, 16, 32, 64]:
        _toggle[collide, w]()
        _toggle[spread, w]()


def test_original_entry_and_owner_survive_table() raises:
    var drops = ArcPointer(List[Int](length=3, fill=0))
    var moves = ArcPointer(0)
    var table = PointerHashMap[Key, LifetimeProbe]()
    for i in range(3):
        _ = table.insert(
            Key(i, i + 99), OwnedPointer(LifetimeProbe(i, drops, moves))
        )
    var before = moves[]
    var row = table.extract_entry(Key(2, 0))
    var ptr = table.extract(Key(0, 0))
    assert_false(table.extract_entry(Key(2, 101)))
    _ = table^
    assert_equal(drops[], [0, 1, 0])
    assert_equal(row.value().key.tag, 101)
    assert_equal(row.value().value[].id, 2)
    assert_equal(ptr.value()[].id, 0)
    _ = ptr^
    _ = row^
    assert_equal(drops[], [1, 1, 1])
    assert_equal(moves[], before)


def test_generic_hash_entry_with_move_only_value() raises:
    var drops = ArcPointer(List[Int](length=3, fill=0))
    var moves = ArcPointer(0)
    var map = HashMap[Key, LifetimeProbe]()
    assert_false(map.extract_entry(Key(1, 0)))
    for i in range(3):
        assert_true(map.insert(Key(i, i + 1), LifetimeProbe(i, drops, moves)))
    var held = map.extract_entry(Key(1, -3))
    assert_equal(map.tombstones(), 1)
    assert_false(map.extract_entry(Key(1, 2)))
    assert_equal(map.tombstones(), 1)
    map.clear()
    assert_equal(drops[], [1, 0, 1])
    assert_equal(held.value().key.tag, 2)
    assert_equal(held.value().value.id, 1)
    _ = held^
    assert_equal(drops[], [1, 1, 1])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
