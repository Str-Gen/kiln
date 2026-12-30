"""Ownership generations and exact callback effects after transfer and clear."""
from std.testing import (
    TestSuite,
    assert_true,
    assert_false,
    assert_equal,
    assert_raises,
)
from std.memory import ArcPointer, OwnedPointer
from datastructures import (
    AddressablePairingHeap,
    PairingHandle,
    PairingHeapError,
)
from pairing_model import Jobs, Key, Row
from lifetime_probe import LifetimeProbe


def test_foreign_before_expired() raises:
    var a = Jobs()
    var b = Jobs()
    var keys = List[Key]()
    var calls = 0

    def project(x: Row) {mut calls} -> Int:
        calls += 1
        return x[1]

    for cycle in range(256):
        var first = len(keys)
        for i in range(7):
            keys.append(b.push((i % 3, first + i)))
        a.meld(b)
        for i in range(first, len(keys)):
            var key = keys[i].copy()
            assert_false(key.expired())
            with assert_raises(error=PairingHeapError.foreign):
                _ = b.read(key, project)
            assert_equal(a.read(key, project), i)
            b.clear()
            assert_true(a.contains(key))
        var fresh = b.push((0, -1))
        if cycle % 2:
            _ = a.pop()
            _ = a.erase(keys[first + 1])
        a.clear()
        a.clear()
        assert_equal(len(a), 0)
        assert_true(b.contains(fresh))
        for i in range(first, len(keys)):
            assert_true(keys[i].expired())
            with assert_raises(error=PairingHeapError.expired):
                _ = b.read(keys[i], project)
        b.clear()
        assert_true(fresh.expired())
    assert_equal(calls, len(keys))
    for k in keys:
        assert_true(k.expired())
        assert_false(a.contains(k))


def _early(a: LifetimeProbe, b: LifetimeProbe) -> Bool:
    return a.id < b.id


def _copy_id(x: LifetimeProbe) -> OwnedPointer[Int]:
    return OwnedPointer(x.id)


def test_move_only_projection_and_destruction() raises:
    comptime Heap = AddressablePairingHeap[LifetimeProbe, _early]
    var destroyed = ArcPointer(List[Int](length=257, fill=0))
    var moves = ArcPointer(0)
    var keys = List[PairingHandle[LifetimeProbe]]()
    var a = Heap()
    var b = Heap()
    for i in range(257):
        keys.append(b.push(LifetimeProbe(i, destroyed, moves)))
        a.meld(b)
    moves[] = 0
    var value = a.read(keys[3], _copy_id)
    assert_equal(value[], 3)
    assert_equal(moves[], 0)
    var handle = a.top_handle()
    a.clear()
    assert_true(handle.expired())
    assert_equal(value[], 3)
    assert_equal(moves[], 0)
    for i in range(257):
        assert_true(keys[i].expired())
        assert_equal(destroyed[][i], 1)
    var h = b.push(LifetimeProbe(1, destroyed, moves))
    _ = b^
    assert_true(h.expired())
    assert_equal(destroyed[][1], 2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
