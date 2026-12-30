"""Move an owner out of a collision chain without invalidating later probes."""

from std.collections import Set
from std.memory import ArcPointer, OwnedPointer, Pointer
from std.testing import TestSuite, assert_true, assert_false, assert_equal
from datastructures import PointerKey, PointerHashSet
from pointer_set_model import Record, ByCode, ByParity
from hash_batch_model import collide, spread, Key as TaggedKey
from lifetime_probe import LifetimeProbe


def _toggle[h: def(Int) thin -> UInt64, w: Int]() raises:
    var table = PointerHashSet[ByCode, h, w]()
    var model = Set[Int]()
    var saved = List[Int](length=259, fill=0)
    var state = UInt32(1337)
    for i in range(3072):
        state = state * 1664525 + 1013904223
        var k = Int(state >> 8) % 259
        var cap = table.capacity()
        var hit = k in model
        if i % 2:
            var obj = table.extract(k)
            assert_equal(Bool(obj), hit)
            if hit:
                assert_equal(Int(obj.value().ptr()), saved[k])
                assert_equal(obj.value()[].code, k)
        else:
            var entry = table.extract_entry(k)
            assert_equal(Bool(entry), hit)
            if hit:
                assert_equal(Int(entry.value().value.ptr()), saved[k])
                assert_equal(entry.value().key, k)
        assert_equal(table.capacity(), cap)
        assert_false(k in table)
        if hit:
            model.remove(k)
        else:
            var item = OwnedPointer(Record(k, i))
            saved[k] = Int(item.ptr())
            assert_true(table.add(item^))
            model.add(k)
        assert_equal(len(table), len(model))
        if i % 113 == 0:
            for j in model:
                assert_equal(Int(Pointer(to=table[j])), saved[j])
    var keys = table.keys()
    for k in keys:
        assert_true(table.extract(k))
        assert_false(table.extract(k))
    assert_equal(len(table), 0)


def test_tombstones() raises:
    comptime for w in [1, 8, 16, 32, 64]:
        _toggle[collide, w]()
        _toggle[spread, w]()


struct Ranked(PointerKey):
    comptime Element = Record
    comptime Key = TaggedKey

    @staticmethod
    def key(value: Record) -> Self.Key:
        return Self.Key(value.code, value.serial)


def test_original_key_representative() raises:
    var table = PointerHashSet[Ranked]()
    _ = table.add(OwnedPointer(Record(1, 2)))
    var entry = table.extract_entry(TaggedKey(1, 7))
    assert_true(entry)
    assert_equal(entry.value().key.tag, 2)
    var owner = entry.take().into_value()
    owner[].code = 9
    owner[].serial = 4
    _ = table.add(owner^)
    assert_false(TaggedKey(1, 2) in table)
    assert_equal(table.keys()[0].tag, 4)
    assert_equal(table[TaggedKey(9, 8)].serial, 4)


def test_owned_after_drop() raises:
    var drops = ArcPointer(List[Int](length=2, fill=0))
    var moves = ArcPointer(0)
    var table = PointerHashSet[ByParity]()
    for i in range(2):
        _ = table.add(OwnedPointer(LifetimeProbe(i, drops, moves)))
    var before = moves[]
    var kept = table.extract(1)
    _ = table^
    assert_equal(drops[], [1, 0])
    assert_equal(kept.value()[].id, 1)
    _ = kept^
    assert_equal(moves[], before)
    assert_equal(drops[], [1, 1])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
