from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    DisjointSparseTable,
    Monoid,
    IntMin,
    IntSum,
    SparseTable,
    SegmentTree,
)


struct _Tags(Monoid):
    comptime Value = String

    @staticmethod
    def identity() -> String:
        return String()

    @staticmethod
    def combine(a: String, b: String) -> String:
        return a + b


def test_every_tagged_interval() raises:
    for n in range(70):
        var values = List[String]()
        for i in range(n):
            values.append("[" + String(i) + "]")
        var table = DisjointSparseTable[_Tags](values)
        assert_equal(len(table), n)
        for start in range(n + 1):
            var expected = String()
            for end in range(start, n + 1):
                var answer = table.query(start, end)
                assert_equal(answer, expected)
                if end < n:
                    expected += values[end]


def test_snapshot_span_and_outputs() raises:
    var values = List[String](capacity=65537)
    for i in range(35):
        values.append(String(i) + "::")
    var full = DisjointSparseTable[_Tags](values)
    var middle = DisjointSparseTable[_Tags](values[1:34])
    for row in full._rows:
        assert_equal(len(row), 35)
        assert_true(row.capacity() < 100)
    var copy = middle.copy()
    values[1] = "changed"
    values.clear()
    var text = middle.query(0, 30)
    text += "*"
    assert_true(text != copy.query(0, 30))
    assert_equal(full.query(1, 31), middle.query(0, 30))
    middle = DisjointSparseTable[_Tags](values)
    assert_equal(len(middle), 0)
    assert_equal(copy.query(1, 3), "2::3::")
    assert_equal(copy.query(32, 33), "33::")
    assert_equal(copy.query(0, 0), "")


def test_numeric_boundaries_against_scans_and_existing_tables() raises:
    var state = UInt64(6801)
    for n in [0, 1, 2, 3, 7, 8, 9, 16, 31, 32, 33, 63, 64, 65, 129, 257]:
        var data = List[Int]()
        for _ in range(n):
            state = state * 6364136223846793005 + 1442695040888963407
            data.append(Int(state >> 32) % 201 - 100)
        var a = DisjointSparseTable[IntSum](data)
        var b = DisjointSparseTable[IntMin](data)
        var sums = SegmentTree[IntSum](data)
        var minima = SparseTable[IntMin](data)
        for l in range(n + 1):
            var total = 0
            var low = Int.max
            for r in range(l, n + 1):
                assert_equal(a.query(l, r), total)
                assert_equal(b.query(l, r), low)
                assert_equal(sums.query(l, r), total)
                assert_equal(minima.query(l, r), low)
                if r < n:
                    total += data[r]
                    low = min(low, data[r])


def test_large_and_invalid_queries() raises:
    var n = 65537
    var table = DisjointSparseTable[IntSum](List[Int](length=n, fill=1))
    for k in range(17):
        var width = 1 << k
        for i in [0, 1, n - width]:
            assert_equal(table.query(i, i + width), width)
    for i in [Int.min, -1, n + 1, Int.max]:
        with assert_raises():
            _ = table.query(i, i)
        with assert_raises():
            _ = table.query(0, i)
        with assert_raises():
            _ = table.query(i, n)
    with assert_raises():
        _ = table.query(3, 2)
    assert_equal(table.query(0, n), n)


@fieldwise_init
struct _Unit(Copyable, Movable):
    pass


struct _Units(Monoid):
    comptime Value = _Unit

    @staticmethod
    def identity() -> _Unit:
        return _Unit()

    @staticmethod
    def combine(a: _Unit, b: _Unit) -> _Unit:
        return _Unit()


def test_zero_sized_value_rows() raises:
    for n in [0, 1, 3, 17]:
        var t = DisjointSparseTable[_Units](List[_Unit](length=n, fill=_Unit()))
        assert_equal(len(t), n)
        for row in t._rows:
            assert_equal(len(row), n)
        for i in range(n + 1):
            _ = t.query(i, n)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
