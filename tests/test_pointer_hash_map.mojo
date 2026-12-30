"""Check one unique owner per key through rehash, move and clear."""
from std.memory import OwnedPointer, ArcPointer, Pointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import HashMap, PointerHashMap, PointerContainerError
from lifetime_probe import LifetimeProbe


def collide(k: Int) -> UInt64:
    return UInt64.max


def _check[w: Int]() raises:
    var index = HashMap[Int, OwnedPointer[Int], collide, w]()
    var model = Dict[Int, OwnedPointer[Int]]()
    var addresses = List[Int]()
    for i in range(129):
        var owner = OwnedPointer(i * 3)
        addresses.append(Int(owner.ptr()))
        assert_true(index.insert(i, owner^))
        model[i] = OwnedPointer(i * 3)
    var m = PointerHashMap(index^)
    for count in [0, 1, 257, 1025, 65]:
        m.reserve(count)
        assert_true(m.capacity() >= 2 * count)
        var keys = m.keys()
        sort(Span(keys))
        assert_equal(len(m), len(model))
        for i in range(129):
            assert_equal(keys[i], i)
            assert_equal(i in m, i in model)
            m[i] += i
            model[i][] += i
            assert_equal(m[i], model[i][])
            assert_equal(Int(Pointer(to=m[i])), addresses[i])
        assert_false(129 in m)
    var cap = m.capacity()
    var moved = m^
    for bad in [-1, Int.min, Int.max]:
        with assert_raises():
            moved.reserve(bad)
        assert_equal(moved.capacity(), cap)
        assert_equal(len(moved), 129)
    moved.clear()
    moved.clear()
    assert_equal(moved.capacity(), cap)
    assert_equal(len(moved), 0)
    assert_equal(len(moved.keys()), 0)
    with assert_raises(error=PointerContainerError.missing_key):
        _ = moved[0]


def test_all_widths_and_wraparound() raises:
    comptime for w in [1, 8, 16, 32, 64]:
        _check[w]()


@fieldwise_init
struct Fixed(not Movable):
    var number: Int


def test_immovable_and_empty() raises:
    var empty = PointerHashMap[String, Fixed]()
    assert_equal(empty.capacity(), 0)
    assert_false("x" in empty)
    with assert_raises(error=PointerContainerError.missing_key):
        _ = empty["x"].number
    var m = HashMap[String, OwnedPointer[Fixed]]()
    var owner = OwnedPointer[Fixed](init_with=lambda () -> Fixed: Fixed(7))
    var address = Int(owner.ptr())
    _ = m.insert("a", owner^)
    var jobs = PointerHashMap(m^)
    jobs.reserve(513)
    jobs["a"].number += 1
    assert_equal(jobs["a"].number, 8)
    assert_equal(Int(Pointer(to=jobs["a"])), address)


def test_move_only_rehash_and_clear() raises:
    var drops = ArcPointer(List[Int](length=65, fill=0))
    var moves = ArcPointer(0)
    var table = HashMap[Int, OwnedPointer[LifetimeProbe]]()
    for i in range(65):
        var owner = OwnedPointer(LifetimeProbe(i, drops, moves))
        var previous = moves[]
        _ = table.insert(i, owner^)
        assert_equal(moves[], previous)
    var before = moves[]
    var keyed = PointerHashMap(table^)
    keyed.reserve(4097)
    assert_equal(moves[], before)
    assert_equal(drops[], List[Int](length=65, fill=0))
    keyed.clear()
    assert_equal(drops[], List[Int](length=65, fill=1))
    _ = keyed^
    assert_equal(drops[], List[Int](length=65, fill=1))


def test_general_hash_map_move_only_values() raises:
    var drops = ArcPointer(List[Int](length=68, fill=0))
    var moves = ArcPointer(0)
    var a = HashMap[Int, LifetimeProbe, collide, 32]()
    var b = HashMap[Int, LifetimeProbe]()
    for i in range(65):
        _ = a.insert(i, LifetimeProbe(i, drops, moves))
    _ = b.insert(0, LifetimeProbe(65, drops, moves))
    assert_equal(b.merge(a), 64)
    assert_equal(a.keys(), [0])
    assert_equal(a.borrow_value(0).id, 0)
    assert_equal(b.setdefault(0, LifetimeProbe(66, drops, moves)).id, 65)
    assert_equal(drops[][66], 1)
    assert_false(b.insert(0, LifetimeProbe(67, drops, moves)))
    assert_equal(drops[][65], 1)
    assert_true(b.remove(0))
    assert_equal(drops[][67], 1)
    assert_equal(b.retain(lambda k, v: k % 2 == 0), 32)
    for i in range(1, 65):
        assert_equal(drops[][i], i % 2)
        if i % 2 == 0:
            assert_equal(b.borrow_value(i).id, i)
    _ = a^
    _ = b^
    assert_equal(drops[], List[Int](length=68, fill=1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
