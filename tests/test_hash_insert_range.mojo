"""Keep first equivalent rows with deletion markers and wrapped probes."""
from std.collections import ImmSpan
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import HashMap, HashEntry
from hash_batch_model import collide, spread, rows, Key, Counted


def _check[h: def(Int) thin -> UInt64, w: Int]() raises:
    var map = HashMap[Int, Int, h, w]()
    var model = Dict[Int, Int]()
    for batch in range(90):
        var input = rows(batch)
        var at = min(len(input), batch % 4)
        var old = len(model)
        var window = ImmSpan(input)[at:]
        for row in window:
            _ = model.setdefault(row.key, row.value)
        assert_equal(map.insert_range(window), len(model) - old)
        assert_equal(len(map), len(model))
        for key in range(113):
            assert_equal(map.get(key), model.get(key))
        var capacity = map.capacity()
        assert_equal(map.insert_range(window), 0)
        assert_equal(map.capacity(), capacity)
        for k in range(batch % 9, 113, 9):
            if k in model:
                _ = model.pop(k)
                assert_true(map.remove(k))


def test_deterministic_collisions() raises:
    comptime for w in [1, 8, 16, 32, 64]:
        _check[spread, w]()
        _check[collide, w]()


def test_no_copy_on_conflict() raises:
    var copies = ArcPointer(0)
    var data = List[HashEntry[Key, Counted]]()
    for i in range(2049):
        data.append(HashEntry(Key(i % 3, i), Counted(i, copies)))
    var map = HashMap[Key, Counted, probe_width=32]()
    _ = map.insert(Key(1, -1), Counted(-1, copies))
    copies[] = 0
    assert_equal(map.insert_range(data), 2)
    assert_equal(copies[], 2)
    assert_equal(map.insert_range(data), 0)
    assert_equal(copies[], 2)
    assert_equal(map.capacity(), 8)
    for k in map.keys():
        var expected = -1 if k.rank == 1 else k.rank
        assert_equal(k.tag, expected)
        assert_equal(map.borrow_value(k).value, expected)
    data[0].value.value = 71
    assert_equal(map.borrow_value(Key(0, 7)).value, 0)


def test_empty_and_capacity_preflight() raises:
    var m = HashMap[Int, Int]()
    var empty = List[HashEntry[Int, Int]]()
    assert_equal(m.insert_range(empty), 0)
    assert_equal(m.capacity(), 0)
    _ = m.insert(1, 2)
    with assert_raises():
        m._check_batch(Int.max)
    assert_equal(m.borrow_value(1), 2)
    assert_equal(m.capacity(), 8)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
