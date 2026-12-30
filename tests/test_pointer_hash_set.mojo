"""Check cached projections, membership, growth and destruction."""

from std.collections import Set
from std.memory import ArcPointer, OwnedPointer, Pointer
from std.testing import (
    TestSuite,
    assert_true,
    assert_false,
    assert_raises,
    assert_equal,
)
from datastructures import PointerKey, PointerHashSet, PointerContainerError
from pointer_set_model import Record, ByCode, ByParity
from hash_batch_model import collide, spread
from lifetime_probe import LifetimeProbe


def _check[h: def(Int) thin -> UInt64, w: Int]() raises:
    var table = PointerHashSet[ByCode, h, w]()
    var keys = Set[Int]()
    var model = Dict[Int, Tuple[Int, Int]]()
    for i in range(769):
        var k = (37 * i + 13) % 257
        var item = OwnedPointer(Record(k, i))
        var address = Int(item.ptr())
        var fresh = k not in keys
        assert_equal(table.add(item^), fresh)
        if fresh:
            model[k] = (i, address)
        keys.add(k)
        assert_equal(k in table, k in keys)
        assert_equal(table[k].serial, model[k][0])
        assert_equal(Int(Pointer(to=table[k])), model[k][1])
    var moved = table^
    for n in [0, 27, 2049, 300]:
        moved.reserve(n)
        assert_true(moved.capacity() >= 2 * n)
        assert_equal(len(moved), len(keys))
        var ordered = moved.keys()
        sort(Span(ordered))
        for k in range(len(keys)):
            assert_equal(ordered[k], k)
            assert_equal(Int(Pointer(to=moved[k])), model[k][1])
    var cap = moved.capacity()
    for bad in [-1, Int.min, Int.max]:
        with assert_raises():
            moved.reserve(bad)
        assert_equal(moved.capacity(), cap)
        assert_equal(len(moved), 257)
    moved.clear()
    moved.clear()
    assert_equal(moved.capacity(), cap)
    assert_equal(len(moved.keys()), 0)
    assert_false(0 in moved)
    with assert_raises(error=PointerContainerError.missing_key):
        _ = moved[0].code


def test_wrapped_and_spread() raises:
    comptime for w in [1, 8, 16, 32, 64]:
        _check[collide, w]()
        _check[spread, w]()


@fieldwise_init
struct Fixed(not Movable):
    var name: String
    var count: ArcPointer[Int]


struct ByName(PointerKey):
    comptime Element = Fixed
    comptime Key = String

    @staticmethod
    def key(value: Fixed) -> String:
        value.count[] += 1
        return value.name.copy()


def test_immovable_projected_once() raises:
    var t = PointerHashSet[ByName]()
    assert_equal(t.capacity(), 0)
    var calls = ArcPointer(0)
    var p = OwnedPointer[Fixed](init_with=lambda () -> Fixed: Fixed("λ", calls))
    var address = Int(p.ptr())
    assert_true(t.add(p^))
    t.reserve(4096)
    assert_true("λ" in t)
    assert_equal(t.keys(), ["λ"])
    assert_equal(Int(Pointer(to=t["λ"])), address)
    assert_equal(calls[], 1)


def test_destruction() raises:
    var drops = ArcPointer(List[Int](length=64, fill=0))
    var moves = ArcPointer(0)
    var table = PointerHashSet[ByParity]()
    for i in range(64):
        var p = OwnedPointer(LifetimeProbe(i, drops, moves))
        var before = moves[]
        assert_equal(table.add(p^), i < 2)
        assert_equal(moves[], before)
        assert_equal(drops[][i], Int(i >= 2))
        assert_equal(table[i % 2].id, i % 2)
    _ = table^
    assert_equal(drops[], List[Int](length=64, fill=1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
