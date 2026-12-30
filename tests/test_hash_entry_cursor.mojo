"""Bounded output, independent cursors and lifetime of copied records."""
from std.collections import MutSpan
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import HashMap, HashEntry
from hash_batch_model import collide, spread, Counted


def _check[h: def(Int) thin -> UInt64, w: Int](n: Int) raises:
    var table = HashMap[Int, Int, h, w]()
    var model = Dict[Int, Int]()
    if n % 2 == 0:
        table.reserve(513)
    for i in range(n):
        var key = (i * 17) % 193
        _ = table.insert(key, i)
        model[key] = i
    for i in range(0, 193, 3):
        if table.remove(i):
            _ = model.pop(i)
    var snapshot = table.entries()
    for chunk in [1, 2, 7, 32, 211]:
        var page = List[HashEntry[Int, Int]](
            length=chunk + 2, fill=HashEntry(Int(-1), Int(-1))
        )
        var seen = Dict[Int, Int]()
        var cursor = table.entry_cursor()
        var at = 0
        while cursor.remaining():
            assert_equal(cursor.read(MutSpan(page)[:0]), 0)
            assert_equal(cursor.remaining(), len(model) - at)
            var saved = cursor.copy()
            for i in range(len(page)):
                page[i].key = -1
                page[i].value = -1
            var got = cursor.read(MutSpan(page)[1 : 1 + chunk])
            assert_equal(got, min(chunk, len(model) - at))
            assert_equal(page[0].key, -1)
            for i in range(got):
                ref row = page[i + 1]
                assert_equal(row.key, snapshot[at + i].key)
                assert_equal(row.value, snapshot[at + i].value)
                assert_true(row.key not in seen)
                seen[row.key] = row.value
            for i in range(got + 1, len(page)):
                assert_equal(page[i].key, -1)
                assert_equal(page[i].value, -1)
            assert_equal(saved.remaining(), len(model) - at)
            assert_equal(saved.read(MutSpan(page)[:1]), 1)
            assert_equal(page[0].key, snapshot[at].key)
            at += got
        assert_equal(cursor.read(MutSpan(page)), 0)
        assert_equal(at, len(model))
        for k in model:
            assert_equal(seen[k], model[k])


def test_pages() raises:
    comptime for w in [1, 8, 16, 32, 64]:
        for n in [0, 1, 7, 31, 64, 127, 193, 513]:
            _check[spread, w](n)
            _check[collide, w](n)


def test_no_hidden_snapshot() raises:
    var copies = ArcPointer(0)
    var map = HashMap[Int, Counted]()
    for i in range(71):
        _ = map.insert(i, Counted(3 * i, copies))
    var page = List[HashEntry[Int, Counted]](
        length=8, fill=HashEntry(Int(-1), Counted(-1, copies))
    )
    copies[] = 0
    var c = map.entry_cursor()
    var d = c.copy()
    assert_equal(copies[], 0)
    assert_equal(c.read(MutSpan(page)), 8)
    assert_equal(d.remaining(), 71)
    assert_equal(copies[], 8)
    assert_equal(d.read(MutSpan(page)[:1]), 1)
    assert_equal(copies[], 9)
    map.clear()
    for row in page:
        assert_equal(row.value.value, 3 * row.key)


def _identity(k: Int) -> UInt64:
    return UInt64(k)


def _with_holes[w: Int]() raises:
    for count in [1, 2, 4, 8, 16, 32, 63, 64, 65, 128, 4097]:
        var t = HashMap[Int, Int, _identity, w]()
        t.reserve(count)
        # Fill the first and last control lanes. In a short table a
        # vector extending past the last slot can see the mirrored prefix.
        var cap = t.capacity()
        for i in range(count):
            var k = i // 2 if i % 2 == 0 else cap - 1 - i // 2
            _ = t.insert(k, i)
        for i in range(1, count // 2, 3):
            _ = t.remove(i)
        var expected = t.entries()
        var live = t.entry_cursor()
        var single = List[HashEntry[Int, Int]](
            length=1, fill=HashEntry(Int(-1), Int(-1))
        )
        for row in expected:
            var other = live.copy()
            assert_equal(live.read(MutSpan(single)), 1)
            assert_equal(single[0].key, row.key)
            assert_equal(single[0].value, row.value)
            assert_equal(other.read(MutSpan(single)), 1)
            assert_equal(single[0].key, row.key)
        assert_equal(live.read(MutSpan(single)), 0)


def test_one_at_a_time_across_control_groups() raises:
    comptime for w in [1, 8, 16, 32, 64]:
        _with_holes[w]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
