"""Transfer unique objects under different hashing and projection policies."""

from std.memory import ArcPointer, OwnedPointer, Pointer
from std.testing import TestSuite, assert_true, assert_false, assert_equal
from datastructures import PointerKey, PointerHashSet
from pointer_set_model import ByCode, ByParity, Record, Saved, check_records
from hash_batch_model import collide, spread
from lifetime_probe import LifetimeProbe


def _change[w: Int]() raises:
    var x = PointerHashSet[ByCode, collide, w]()
    var y = PointerHashSet[ByCode, spread, 16]()
    var a = Dict[Int, Saved]()
    var b = Dict[Int, Saved]()
    for i in range(513):
        var p = OwnedPointer(Record(i, i))
        a[i] = Saved(i, Int(p.ptr()))
        _ = x.add(p^)
        if i % 3 == 0:
            var other = OwnedPointer(Record(i, i + 513))
            b[i] = Saved(i + 513, Int(other.ptr()))
            _ = y.add(other^)
    var cap = x.capacity()
    for i in range(0, 600, 2):
        var can = i in a and i not in b
        assert_equal(y.transfer(x, i), can)
        if can:
            b[i] = a.pop(i)
        assert_equal(x.capacity(), cap)
    check_records(x, a)
    check_records(y, b)
    var transferred = List[Int]()
    for k in a:
        if k not in b:
            b[k] = a[k]
            transferred.append(k)
    assert_equal(y.merge(x), len(transferred))
    for k in transferred:
        _ = a.pop(k)
    assert_equal(y.merge(x), 0)
    check_records(x, a)
    check_records(y, b)
    assert_equal(x.capacity(), cap)
    x.clear()
    assert_equal(y.merge(x), 0)
    assert_equal(x.merge(y), len(b))
    check_records(x, b)
    assert_equal(len(y), 0)


def test_all_widths() raises:
    comptime for w in [1, 8, 16, 32, 64]:
        _change[w]()


struct ByGroup(PointerKey):
    comptime Element = Record
    comptime Key = String

    @staticmethod
    def key(value: Record) -> String:
        return String(value.serial % 7)


def test_reproject_order() raises:
    var x = PointerHashSet[ByCode, collide, 32]()
    var y = PointerHashSet[ByGroup]()
    var addresses = List[Int]()
    for i in range(257):
        var p = OwnedPointer(Record(i, i + 17))
        addresses.append(Int(p.ptr()))
        _ = x.add(p^)
    assert_false(y.transfer(x, 257))
    assert_equal(y.capacity(), 0)
    for i in range(256, -1, -1):
        var fresh = i >= 250
        assert_equal(y.transfer(x, i), fresh)
        assert_equal(i in x, not fresh)
        if not fresh:
            assert_equal(Int(Pointer(to=x[i])), addresses[i])
    assert_equal(len(y), 7)
    for i in range(250, 257):
        var k = String((i + 17) % 7)
        assert_equal(Int(Pointer(to=y[k])), addresses[i])
        assert_true(x.transfer(y, k))
    assert_equal(len(y), 0)
    assert_equal(len(x), 257)
    for i in range(257):
        assert_equal(Int(Pointer(to=x[i])), addresses[i])


struct ById(PointerKey):
    comptime Element = LifetimeProbe
    comptime Key = Int

    @staticmethod
    def key(value: LifetimeProbe) -> Int:
        return value.id


def test_single_ownership() raises:
    var drops = ArcPointer(List[Int](length=3, fill=0))
    var moves = ArcPointer(0)
    var x = PointerHashSet[ById]()
    var y = PointerHashSet[ByParity]()
    for i in range(3):
        _ = x.add(OwnedPointer(LifetimeProbe(i, drops, moves)))
    var before = moves[]
    assert_true(y.transfer(x, 2))
    assert_false(y.transfer(x, 0))
    assert_true(y.transfer(x, 1))
    assert_equal(moves[], before)
    assert_equal(drops[], [0, 0, 0])
    _ = x^
    assert_equal(drops[], [1, 0, 0])
    _ = y^
    assert_equal(drops[], [1, 1, 1])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
