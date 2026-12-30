"""Promote and demote while retaining every original handle."""
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from std.memory import ArcPointer
from datastructures import AddressablePairingHeap, PairingHeapError
from pairing_model import Jobs, Key, check, load
from lifetime_probe import LifetimeProbe


def test_repeated_changes_at_all_depths() raises:
    var a = Jobs()
    var b = Jobs()
    var keys = List[Key]()
    var values = List[Optional[Int]]()
    load(a, b, keys, values, 257)
    a.meld(b)
    for t in range(4096):
        var i = (t * 41 + t // 11) % 257
        if t % 7 == 0:
            i = a.peek()[1]
        var p = (t * 19 + t // 13) % 43 - 11
        if t % 5 == 0:
            p = values[i].value()
        if t % 139 == 0:
            b.meld(a)
            swap(a, b)
        var old = a.update(keys[i], (p, i))
        assert_equal(old[1], i)
        assert_equal(old[0], values[i].value())
        values[i] = p
        check(a, values)
        assert_true(a.contains(keys[i]) and not b.contains(keys[i]))
    while len(a):
        var row = a.pop()
        assert_true(not a.contains(keys[row[1]]))
        values[row[1]] = None
        check(a, values)


def _small(x: LifetimeProbe, y: LifetimeProbe) -> Bool:
    return x.id % 3 < y.id % 3


def test_returns_old_owner_even_at_equal_priority() raises:
    comptime Heap = AddressablePairingHeap[LifetimeProbe, _small]
    var a = Heap()
    var b = Heap()
    var drops = ArcPointer(List[Int](length=9, fill=0))
    var moves = ArcPointer(0)
    var key = b.push(LifetimeProbe(1, drops, moves))
    _ = a.push(LifetimeProbe(2, drops, moves))
    a.meld(b)
    with assert_raises(error=PairingHeapError.foreign):
        _ = b.update(key, LifetimeProbe(3, drops, moves))
    assert_equal(drops[][3], 1)
    var old = a.update(key, LifetimeProbe(4, drops, moves))
    assert_equal(a.peek().id, 4)
    assert_equal(old.id, 1)
    assert_equal(drops[][1], 0)
    _ = old^
    assert_equal(drops[][1], 1)
    assert_equal(a.update(key, LifetimeProbe(6, drops, moves)).id, 4)
    assert_equal(a.update(key, LifetimeProbe(8, drops, moves)).id, 6)
    while len(a):
        _ = a.pop()
    with assert_raises(error=PairingHeapError.expired):
        _ = a.update(key, LifetimeProbe(5, drops, moves))
    for i in [1, 2, 3, 4, 5, 6, 8]:
        assert_equal(drops[][i], 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
