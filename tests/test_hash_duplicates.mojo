"""Ordered duplicate effects, equal keys with distinct labels and value copying."""
from std.collections import ImmSpan
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal
from datastructures import HashMap, HashEntry
from hash_batch_model import collide, spread, rows, Key, Counted


def _check[h: def(Int) thin -> UInt64, w: Int]() raises:
    var table = HashMap[Int, Int, h, w]()
    var expected = Dict[Int, Int]()
    var aggregate = HashMap[Int, Int, h, w]()
    var model = List[Int](length=113, fill=-1)
    var calls = List[Int]()
    var trace = List[Int]()

    def combine(key: Int, mut value: Int, row: HashEntry[Int, Int]) {mut calls}:
        calls.append(key)
        calls.append(value)
        calls.append(row.value)
        value = (value * 19 + row.value) % 100003

    for batch in range(75):
        var input = rows(batch)
        var span = ImmSpan(input)[min(len(input), batch % 4) :]
        var prior = len(expected)
        var update = Dict[Int, Int]()
        for row in span:
            update[row.key] = row.value
            var old = model[row.key]
            if old < 0:
                model[row.key] = row.value
            else:
                trace.append(row.key)
                trace.append(old)
                trace.append(row.value)
                model[row.key] = (old * 19 + row.value) % 100003
        expected.update(update)
        assert_equal(table.insert_or_assign_range(span), len(expected) - prior)
        assert_equal(
            aggregate.insert_range(span, on_duplicate=combine),
            len(expected) - prior,
        )
        for k in expected:
            assert_equal(table.borrow_value(k), expected[k])
            assert_equal(aggregate.borrow_value(k), model[k])
        assert_equal(calls, trace)
        trace.clear()
        calls.clear()
        for key in range(batch % 9, 113, 9):
            if key in expected:
                _ = expected.pop(key)
                model[key] = -1
                _ = table.remove(key)
                _ = aggregate.remove(key)


def test_policies_across_widths() raises:
    comptime for w in [1, 8, 16, 32, 64]:
        _check[spread, w]()
        _check[collide, w]()


def test_key_representatives_and_copy_counts() raises:
    var map = HashMap[Key, Counted]()
    var copies = ArcPointer(0)
    var data = List[HashEntry[Key, Counted]]()
    for i in range(24):
        data.append(HashEntry(Key(i % 3, i), Counted(i, copies)))
    var seen = List[Int]()

    def fold(
        key: Key, mut before: Counted, row: HashEntry[Key, Counted]
    ) {mut seen}:
        seen.append(key.tag)
        seen.append(row.key.tag)
        before.value += row.value.value

    copies[] = 0
    assert_equal(map.insert_range(data, on_duplicate=fold), 3)
    assert_equal(copies[], 3)
    assert_equal(len(seen), 42)
    for i in range(21):
        assert_equal(seen[2 * i], i % 3)
        assert_equal(seen[2 * i + 1], i + 3)
    assert_equal(map.borrow_value(Key(0, 0)).value, 84)
    assert_equal(map.insert_or_assign_range(data), 0)
    assert_equal(copies[], 27)
    for key in map.keys():
        assert_equal(key.tag, key.rank)
        assert_equal(map.borrow_value(key).value, key.rank + 21)
    assert_equal(data[0].value.value, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
