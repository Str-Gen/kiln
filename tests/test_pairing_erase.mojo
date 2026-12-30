"""Erase after updates, including internal nodes, roots and equal ties."""
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from std.memory import ArcPointer
from datastructures import (
    AddressablePairingHeap,
    PairingHandle,
    PairingHeapError,
)
from pairing_model import Jobs, Key, check, load
from lifetime_probe import LifetimeProbe


def test_erase_and_reprioritize() raises:
    for seed in range(16):
        var a = Jobs()
        var b = Jobs()
        var keys = List[Key]()
        var values = List[Optional[Int]]()
        load(a, b, keys, values, 257)
        a.meld(b)
        for t in range(257):
            var i = (t * 41 + seed * 31) % 257
            if t % 5 == 0:
                i = a.peek()[1]
            while not values[i]:
                i = (i + 1) % 257
            if t % 3 == 0:
                var j = a.peek()[1]
                var priority = t % 29 + 10
                _ = a.update(keys[j], (priority, j))
                values[j] = priority
            if t % 19 == 0:
                b.meld(a)
                swap(a, b)
            var key = keys[i].copy()
            with assert_raises(error=PairingHeapError.foreign):
                _ = b.erase(key)
            var old = a.erase(key)
            assert_equal(old[1], i)
            assert_equal(old[0], values[i].value())
            values[i] = None
            assert_true(not a.contains(keys[i]) and not b.contains(key))
            with assert_raises(error=PairingHeapError.expired):
                _ = a.erase(keys[i])
            check(a, values)


def _ties(a: LifetimeProbe, b: LifetimeProbe) -> Bool:
    return a.id % 2 < b.id % 2


def test_move_only_ties() raises:
    comptime Heap = AddressablePairingHeap[LifetimeProbe, _ties]
    var a = Heap()
    var b = Heap()
    var drops = ArcPointer(List[Int](length=257, fill=0))
    var moves = ArcPointer(0)
    var keys = List[PairingHandle[LifetimeProbe]]()
    for i in range(257):
        keys.append(b.push(LifetimeProbe(i, drops, moves)))
    a.meld(b)
    for t in range(257):
        var i = t * 41 % 257
        var item = a.erase(keys[i])
        assert_equal(item.id, i)
        assert_equal(drops[][i], 0)
        _ = item^
        assert_equal(drops[][i], 1)
        assert_equal(len(a), 256 - t)
    for i in range(257):
        assert_equal(drops[][i], 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
