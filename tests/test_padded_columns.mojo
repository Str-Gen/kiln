"""Lazy padding by coordinate, ownership and per-row callback order."""

from std.collections import ImmSpan
from std.iter import zip
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import ColumnPadding, padded_columns, ViewError


@fieldwise_init
struct _Fill(ColumnPadding, Movable):
    comptime Element = Int
    var log: ArcPointer[List[Int]]

    def fill(self, i: Int, j: Int) -> Int:
        self.log[].append(100 * i + j)
        return -1000 - 100 * j - i


def test_lazy_policy_and_bounds() raises:
    var cols: List[List[Int]] = [[], [1, 2], [], [3]]
    var events = ArcPointer(List[Int]())
    var rows = padded_columns(ImmSpan(cols), _Fill(events.copy()))
    assert_equal(len(rows), 2)
    var it = rows.__iter__()
    for bad in [Int.min, -1, 2, Int.max]:
        with assert_raises(error=ViewError.index_out_of_bounds):
            _ = rows[bad]
    assert_equal(len(events[]), 0)
    assert_equal(next(it), [-1000, 1, -1200, 3])
    assert_equal(events[], [0, 2])
    assert_equal(it.bounds()[0], 1)
    assert_equal(next(it), [-1001, 2, -1201, -1301])
    for _ in range(2):
        with assert_raises():
            _ = next(it)
    assert_equal(events[], [0, 2, 100, 102, 103])
    assert_equal(rows[0], [-1000, 1, -1200, 3])
    var owned = rows^.__iter__()
    assert_equal(next(owned), [-1000, 1, -1200, 3])
    assert_equal(events[], [0, 2, 100, 102, 103, 0, 2, 0, 2])


def test_nested_fill_copies_and_resize() raises:
    var cols: List[List[List[Int]]] = [[[1], [2]], []]
    var fill: List[Int] = [9]
    var rows = padded_columns(ImmSpan(cols), fill=fill^)
    var copied = rows.copy()
    var row = rows[0]
    row[0].append(99)
    row[1].append(77)
    assert_equal(copied[0][0], [1])
    assert_equal(copied[0][1], [9])
    assert_equal(rows[1][1], [9])
    _ = cols[0].pop()
    cols[1].append([4])
    assert_equal(rows[0][1], [4])
    assert_equal(rows[1][0], [9])
    assert_equal(row[0], [1, 99])
    assert_equal(row[1], [9, 77])


def test_shapes_and_stdlib() raises:
    var events = ArcPointer(List[Int]())
    for count in range(18):
        for seed in range(18):
            var cols = List[List[Int]]()
            var height = 0
            for j in range(count):
                var n = (seed * (j + 2)) % 13
                var col = List[Int]()
                for i in range(n):
                    col.append(100 * j + i)
                height = max(height, n)
                cols.append(col^)
            var rows = padded_columns(ImmSpan(cols), _Fill(events.copy()))
            assert_equal(len(rows), height)
            var i = 0
            for row in rows:
                assert_equal(len(row), count)
                for j in range(count):
                    var key = 100 * j + i
                    assert_equal(
                        row[j], key if i < len(cols[j]) else -1000 - key
                    )
                i += 1
            assert_equal(i, height)
    var x: List[Int] = [1, -1, -1]
    var y: List[Int] = [4, 5, 6]
    var z: List[Int] = [-1, -1, -1]
    var cols: List[List[Int]] = [[1], [4, 5, 6], []]
    var rows = padded_columns(ImmSpan(cols), fill=-1)
    var i = 0
    for a, b, c in zip(x, y, z):
        assert_equal(rows[i], [a, b, c])
        i += 1


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
