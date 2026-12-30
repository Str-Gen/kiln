"""Return duplicate owners intact with their original addresses."""

from std.memory import ArcPointer, OwnedPointer, Pointer
from std.testing import TestSuite, assert_true, assert_false, assert_equal
from datastructures import PointerKey, PointerHashSet
from pointer_set_model import ByCode, ByParity, Record
from hash_batch_model import collide, spread
from lifetime_probe import LifetimeProbe


def _check[h: def(Int) thin -> UInt64, w: Int]() raises:
    var table = PointerHashSet[ByCode, h, w]()
    var model = Dict[Int, Tuple[Int, Int]]()
    var state = UInt32(20261230)
    for i in range(1536):
        state = state * 1664525 + 1013904223
        var k = Int(state >> 8) % 257
        var item = OwnedPointer(Record(k, i))
        var address = Int(item.ptr())
        var cap = table.capacity()
        var fresh = k not in model
        var pending: Optional[OwnedPointer[Record]]
        if i % 2:
            pending = table.insert(item^)
        else:
            pending = Optional(item^)
            assert_equal(table.try_insert(pending), fresh)
        assert_equal(Bool(pending), not fresh)
        if fresh:
            model[k] = (i, address)
        else:
            assert_equal(table.capacity(), cap)
            assert_equal(Int(pending.value().ptr()), address)
            assert_equal(pending.value()[].serial, i)
            assert_equal(pending.value()[].code, k)
        assert_equal(table[k].serial, model[k][0])
        assert_equal(Int(Pointer(to=table[k])), model[k][1])
        assert_equal(len(table), len(model))


def test_growth_and_rejection() raises:
    comptime for w in [1, 8, 16, 32, 64]:
        _check[spread, w]()
        _check[collide, w]()


@fieldwise_init
struct Fixed(not Movable):
    var id: Int
    var calls: ArcPointer[Int]


struct ById(PointerKey):
    comptime Element = Fixed
    comptime Key = Int

    @staticmethod
    def key(value: Fixed) -> Int:
        value.calls[] += 1
        return value.id


def test_pending_retry() raises:
    var table = PointerHashSet[ById]()
    var calls = ArcPointer(0)
    var pending = Optional[OwnedPointer[Fixed]](None)
    assert_false(table.try_insert(pending))
    assert_equal(table.capacity(), 0)
    _ = table.add(
        OwnedPointer[Fixed](init_with=lambda () -> Fixed: Fixed(5, calls))
    )
    pending = OwnedPointer[Fixed](init_with=lambda () -> Fixed: Fixed(5, calls))
    var address = Int(pending.value().ptr())
    for i in range(17):
        assert_false(table.try_insert(pending))
        assert_equal(calls[], i + 2)
        assert_equal(Int(pending.value().ptr()), address)
    pending.value()[].id = 6
    assert_true(table.try_insert(pending))
    assert_false(pending)
    assert_false(table.try_insert(pending))
    assert_equal(Int(Pointer(to=table[6])), address)
    assert_equal(calls[], 19)


def test_lifetimes() raises:
    var drops = ArcPointer(List[Int](length=4, fill=0))
    var moves = ArcPointer(0)
    var target = PointerHashSet[ByParity]()
    var spare = PointerHashSet[ByParity]()
    for i in range(4):
        var p = OwnedPointer(LifetimeProbe(i, drops, moves))
        var before = moves[]
        var pending = target.insert(p^)
        assert_equal(spare.try_insert(pending), i >= 2)
        assert_false(pending)
        assert_equal(moves[], before)
        assert_equal(drops[][i], 0)
    _ = target^
    assert_equal(drops[], [1, 1, 0, 0])
    _ = spare^
    assert_equal(drops[], [1, 1, 1, 1])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
