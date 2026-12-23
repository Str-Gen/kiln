from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import RankedMultiMap


@fieldwise_init
struct _Row(Copyable, Movable):
    var key: Int
    var stamp: Int


def _before(a: _Row, b: _Row) -> Bool:
    return a.key < b.key


def test_sorted_model() raises:
    var m = RankedMultiMap[Int, Int]()
    var rows = List[_Row]()
    var s = UInt64(501)
    for i in range(1500):
        s = s * 6364136223846793005 + 1442695040888963407
        var k = Int((s >> 32) % 29) - 14
        if not len(rows) or i % 5 < 3:
            var rank = m.insert(k, i)
            rows.append(_Row(k, i))
            sort[stable=True](rows, _before)
            assert_equal(rows[rank].stamp, i)
        else:
            var j = Int((s >> 8) % UInt64(len(rows)))
            var old = rows.pop(j)
            var erased = m.erase(j)
            assert_equal(erased.key, old.key)
            assert_equal(erased.value, old.stamp)
        assert_equal(len(m), len(rows))
        var lower = 0
        var upper = 0
        var included = 0
        for j in range(len(rows)):
            var row = m.select(j)
            assert_equal(row.key, rows[j].key)
            assert_equal(row.value, rows[j].stamp)
            lower += Int(row.key < k)
            upper += Int(row.key <= k)
            included += Int(k <= row.key < k + 5)
        assert_equal(m.rank(k), lower)
        assert_equal(m.upper_rank(k), upper)
        assert_equal(m.count(k), upper - lower)
        assert_equal(m.range_count(k, k + 5), included)


def test_errors_and_ownership() raises:
    var m = RankedMultiMap[String, List[Int]]()
    assert_equal(m.rank("a"), 0)
    assert_equal(m.upper_rank("a"), 0)
    assert_equal(m.range_count("a", "z"), 0)
    with assert_raises():
        _ = m.select(0)
    with assert_raises():
        _ = m.erase(-1)
    _ = m.insert("a", [1])
    m._next = UInt64.max - 1
    assert_equal(m.insert("a", [2]), 1)
    with assert_raises():
        _ = m.insert("b", [3])
    with assert_raises():
        _ = m.range_count("b", "a")
    with assert_raises():
        _ = m.erase(2)
    assert_equal(m.range_count("a", "a"), 0)
    assert_equal(len(m), 2)
    var copy = m.copy()
    var saved = m.select(0)
    saved.value[0] = 77
    assert_equal(m.erase(0).value[0], 1)
    assert_equal(m.erase(0).value[0], 2)
    assert_equal(m.insert("a", [4]), 0)
    assert_equal(copy.select(0).value[0], 1)
    assert_equal(copy.select(1).value[0], 2)


@fieldwise_init
struct _Tag(Comparable, Copyable, Movable):
    var id: Int
    var calls: ArcPointer[Int]

    def __lt__(self, other: Self) -> Bool:
        self.calls[] += 1
        return self.id // 4096 < other.id // 4096

    def __eq__(self, other: Self) -> Bool:
        return self.id == other.id


def test_no_equal_run_scan() raises:
    var calls = ArcPointer(0)
    var m = RankedMultiMap[_Tag, Int]()
    for i in range(4096):
        assert_equal(m.insert(_Tag(i, calls), i), i)
    calls[] = 0
    assert_equal(m.count(_Tag(77, calls)), 4096)
    assert_true(calls[] <= 52)
    var moved = m^
    for i in range(4096):
        assert_equal(moved.erase(0).key.id, i)
    assert_equal(len(moved), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
