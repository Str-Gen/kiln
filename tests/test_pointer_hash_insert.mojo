"""Keep the first representative and never consume a pending duplicate."""

from std.memory import OwnedPointer, ArcPointer, Pointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import PointerHashMap, PointerContainerError
from hash_batch_model import collide, spread, Key
from lifetime_probe import LifetimeProbe


def _check[h: def(Int) thin -> UInt64, w: Int]() raises:
    var table = PointerHashMap[Int, Int, h, w]()
    var model = Dict[Int, Int]()
    var address = Dict[Int, Int]()
    var state = UInt32(20261230)
    for i in range(2048):
        state = state * 1664525 + 1013904223
        var k = Int(state >> 8) % 257
        var owner = OwnedPointer(i)
        var incoming = Int(owner.ptr())
        var hit = k in model
        var cap = table.capacity()
        if i % 4 == 0 and hit:
            var old = table.replace(k, owner^)
            assert_equal(Int(old.ptr()), address[k])
            assert_equal(old[], model[k])
            model[k] = i
            address[k] = incoming
        else:
            if i % 2:
                var held = table.insert(k, owner^)
                assert_equal(Bool(held), hit)
                if held:
                    var item = held.take()
                    assert_equal(Int(item.ptr()), incoming)
                    assert_equal(item[], i)
            else:
                var pending = Optional(owner^)
                assert_equal(table.try_insert(k, pending), not hit)
                assert_equal(Bool(pending), hit)
                if pending:
                    assert_equal(Int(pending.value().ptr()), incoming)
                    assert_equal(pending.value()[], i)
            if hit:
                assert_equal(table.capacity(), cap)
            else:
                model[k] = i
                address[k] = incoming
        assert_equal(len(table), len(model))
        assert_equal(table[k], model[k])
        assert_equal(Int(Pointer(to=table[k])), address[k])
    for key in model:
        assert_equal(table[key], model[key])
        assert_equal(Int(Pointer(to=table[key])), address[key])


def test_scalar_and_grouped_ownership() raises:
    comptime for w in [1, 8, 16, 32, 64]:
        _check[spread, w]()
        _check[collide, w]()


def test_representative_and_full_load() raises:
    var m = PointerHashMap[Key, String]()
    var none = Optional[OwnedPointer[String]]()
    assert_false(m.try_insert(Key(7, 5), none))
    assert_equal(m.capacity(), 0)
    for k in range(4):
        assert_false(m.insert(Key(k, k + 1), OwnedPointer(String(k))))
    var cap = m.capacity()
    var rejected = m.insert(Key(1, 99), OwnedPointer(String("other")))
    assert_equal(m.capacity(), cap)
    assert_equal(rejected.value()[], "other")
    assert_equal(m[Key(1, -1)], "1")
    assert_false(m.try_insert(Key(1, 43), rejected))
    assert_true(m.try_insert(Key(7, 22), rejected))
    assert_false(rejected)
    var old = m.replace(Key(1, 17), OwnedPointer(String("new")))
    assert_equal(old[], "1")
    for k in m.keys():
        assert_equal(k.tag, 22 if k.rank == 7 else k.rank + 1)


def test_destruction_on_miss_duplicate_and_drop() raises:
    var destroyed = ArcPointer(List[Int](length=4, fill=0))
    var moves = ArcPointer(0)
    var map = PointerHashMap[String, LifetimeProbe]()
    with assert_raises(error=PointerContainerError.missing_key):
        _ = map.replace("x", OwnedPointer(LifetimeProbe(0, destroyed, moves)))
    assert_equal(destroyed[], [1, 0, 0, 0])
    _ = map.insert("x", OwnedPointer(LifetimeProbe(1, destroyed, moves)))
    var duplicate = map.insert(
        "x", OwnedPointer(LifetimeProbe(2, destroyed, moves))
    )
    var old = map.replace("x", OwnedPointer(LifetimeProbe(3, destroyed, moves)))
    assert_equal(destroyed[], [1, 0, 0, 0])
    _ = map^
    assert_equal(destroyed[], [1, 0, 0, 1])
    _ = old^
    assert_equal(destroyed[], [1, 1, 0, 1])
    _ = duplicate^
    assert_equal(destroyed[], [1, 1, 1, 1])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
