"""Move entries under a new digest without losing source conflicts."""
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import HashMap, HashEntry
from hash_batch_model import spread, collide, Key, Counted


def _check[a: Int, b: Int]() raises:
    var source = HashMap[Int, Int, collide, a]()
    var target = HashMap[Int, Int, spread, b]()
    var left = Dict[Int, Int]()
    var right = Dict[Int, Int]()
    source.reserve(1025)
    assert_equal(target.merge(source), 0)
    assert_equal(target.capacity(), 0)
    for batch in range(24):
        for j in range(65):
            var key = (batch * 13 + j * 23) % 137
            var value = batch * 127 + j
            _ = source.insert(key, value)
            left[key] = value
            if (j + batch) % 3 == 0:
                _ = target.insert(key, -value - 1)
                right[key] = -value - 1
        for k in range(batch % 5, 137, 5):
            if k in left:
                _ = left.pop(k)
                assert_true(source.remove(k))
        var count = 0
        for k in range(137):
            if k in left and k not in right:
                right[k] = left.pop(k)
                count += 1
        var capacity = source.capacity()
        var holes = source.tombstones()
        assert_equal(target.merge(source), count)
        assert_equal(source.tombstones(), holes + count)
        assert_equal(source.capacity(), capacity)
        assert_equal(target.merge(source), 0)
        assert_equal(len(target), len(right))
        assert_equal(len(source), len(left))
        for k in range(137):
            assert_equal(target.get(k), right.get(k))
            assert_equal(source.get(k), left.get(k))
        for k in range(batch % 7, 137, 7):
            if k in right:
                _ = right.pop(k)
                assert_true(target.remove(k))
    target.clear()
    var moved = len(source)
    assert_equal(target.merge(source), moved)
    assert_equal(len(source), 0)
    assert_equal(source.merge(target), moved)
    for k in left:
        assert_equal(source.borrow_value(k), left[k])


def test_scalar_and_grouped_layouts() raises:
    comptime for w in [1, 8, 16, 32, 64]:
        _check[1, w]()
        _check[w, 32]()


def test_no_copy_and_distinct_representatives() raises:
    var copies = ArcPointer(0)
    var a = HashMap[Key, Counted]()
    var b = HashMap[Key, Counted]()
    for i in range(130):
        _ = a.insert(Key(i, i), Counted(i, copies))
        if i % 7 == 0:
            _ = b.insert(Key(i, i + 1000), Counted(i + 1000, copies))
    copies[] = 0
    assert_equal(b.merge(a), 111)
    assert_equal(a.merge(b), 111)
    assert_equal(b.merge(a), 111)
    assert_equal(copies[], 0)
    for key in b.keys():
        var tag = key.rank + 1000 if key.rank % 7 == 0 else key.rank
        assert_equal(key.tag, tag)
        assert_equal(b.borrow_value(key).value, tag)
    for key in a.keys():
        assert_equal(key.rank % 7, 0)
        assert_equal(key.rank, key.tag)
        assert_equal(a.borrow_value(key).value, key.tag)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
