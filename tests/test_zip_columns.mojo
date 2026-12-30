"""Runtime arity, exact ragged bounds, nested lifetimes and mutable cells."""

from std.collections import ImmSpan, MutSpan
from std.iter import zip
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import zip_columns, ZipPolicy, ViewError


def test_runtime_shape() raises:
    for count in range(20):
        for seed in range(31):
            var cols = List[List[Int]]()
            var height = 0 if not count else Int.max
            var same = True
            for j in range(count):
                var size = (seed * 7 + j * (seed % 5)) % 17
                var col = List[Int]()
                for i in range(size):
                    col.append(j * 100 + i)
                if j and size != len(cols[0]):
                    same = False
                height = min(height, size)
                cols.append(col^)
            var rows = zip_columns(ImmSpan(cols))
            assert_equal(len(rows), height)
            var it = rows.__iter__()
            for i in range(height):
                assert_equal(it.bounds()[1].value(), height - i)
                var row = next(it)
                assert_equal(len(row), count)
                for j in range(count):
                    assert_equal(row[j], j * 100 + i)
                    assert_equal(rows[i][j], cols[j][i])
            for _ in range(2):
                with assert_raises():
                    _ = next(it)
            if same:
                assert_equal(
                    len(zip_columns(ImmSpan(cols), policy=ZipPolicy.equal)),
                    height,
                )
            else:
                with assert_raises(error=ViewError.length_mismatch):
                    _ = zip_columns(ImmSpan(cols), policy=ZipPolicy.equal)


def test_stdlib_and_bounds() raises:
    var cols: List[List[String]] = [
        ["a", "b", "c"],
        ["d", "e"],
        ["f", "g"],
        ["h", "i", "j"],
    ]
    var rows = zip_columns(ImmSpan(cols))
    var owned = rows.copy().__iter__()
    for a, b, c, d in zip(cols[0], cols[1], cols[2], cols[3]):
        var row = next(owned)
        assert_equal(row[0], a)
        assert_equal(row[1], b)
        assert_equal(row[2], c)
        assert_equal(row[3], d)
    assert_equal(owned.bounds()[0], 0)
    for i in [Int.min, -1, 2, Int.max]:
        with assert_raises(error=ViewError.index_out_of_bounds):
            _ = rows[i]
    var row = rows[0]
    for j in [Int.min, -1, 4, Int.max]:
        with assert_raises(error=ViewError.index_out_of_bounds):
            _ = row[j]


@fieldwise_init
struct _Record(Movable):
    var id: Int


def test_move_only_aliases() raises:
    var cols = List[List[_Record]]()
    for j in range(12):
        var column = List[_Record]()
        for i in range(8):
            column.append(_Record(100 * j + i))
        cols.append(column^)
    var rows = zip_columns(MutSpan(cols), policy=ZipPolicy.equal)
    var alias = rows.copy()
    for i in range(len(rows)):
        var row = rows[i]
        var again = row.copy()
        for j in range(len(row)):
            row[j].id += 9
            assert_equal(again[j].id, 100 * j + i + 9)
            assert_equal(alias[i][j].id, 100 * j + i + 9)
    for j in range(len(cols)):
        for i in range(len(cols[j])):
            assert_equal(cols[j][i].id, 100 * j + i + 9)


def test_descriptor_and_height() raises:
    var cols: List[List[Int]] = [[1, 2], [3, 4]]
    var rows = zip_columns(ImmSpan(cols))
    var row = rows[1]
    cols[1].append(5)
    assert_equal(len(rows), 2)
    assert_equal(row[1], 4)
    _ = cols[1].pop()
    _ = cols[1].pop()
    with assert_raises(error=ViewError.index_out_of_bounds):
        _ = row[1]
    assert_equal(rows[0][1], 3)
    cols[1].append(9)
    assert_equal(row[1], 9)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
