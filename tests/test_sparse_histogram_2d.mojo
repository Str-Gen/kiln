from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    DenseHistogram2D,
    SparseHistogram2D,
    IntegerAxis,
    HistogramCell,
)


def _check(h: SparseHistogram2D, d: DenseHistogram2D) raises:
    var rows = h.row_axis()
    var cols = h.column_axis()
    var found = Dict[Tuple[Int, Int], UInt64]()
    for cell in h.occupied():
        var key = (cell.row, cell.column)
        assert_true(key not in found)
        assert_true(cell.count > 0)
        found[key] = cell.count
    assert_equal(len(found), len(h))
    assert_true(h.capacity() <= max(8, 8 * len(h)))
    for i in range(-1, len(rows) + 1):
        for j in range(-1, len(cols) + 1):
            assert_equal(h.count(i, j), d.count(i, j))
            assert_equal(found.get((i, j), 0), d.count(i, j))


def test_agreement_under_edits() raises:
    var rows = IntegerAxis(-2, 3)
    var cols = IntegerAxis(3, 11)
    var h = SparseHistogram2D(rows, cols)
    var d = DenseHistogram2D(rows, cols)
    _check(h, d)
    h.fill(0, 0, 0)
    h.set_count(-1, -1, 0)
    assert_equal(h.capacity(), 0)
    var s = UInt64(2201)
    for step in range(4096):
        s = s * 6364136223846793005 + 1442695040888963407
        var x = Int((s >> 32) % 11) - 5
        var y = Int((s >> 24) % 14)
        var w = s % 17
        if step % 5 < 2:
            var i = rows.index(x)
            var j = cols.index(y)
            var v = w if step % 5 else UInt64(0)
            h.set_count(i, j, v)
            d.set_count(i, j, v)
        else:
            h.fill(x, y, w)
            d.fill(x, y, w)
        _check(h, d)


def test_huge_sparse_domain_and_reclamation() raises:
    var widest = IntegerAxis(Int.min, -3)
    var h = SparseHistogram2D(widest, widest)
    assert_equal(h.shape()[0], Int.max)
    assert_equal(h.shape()[1], Int.max)
    for i in range(4096):
        h.fill(Int.min + i, -4 - i, UInt64(i + 1))
    assert_equal(len(h), 4096)
    assert_equal(h.capacity(), 8192)
    var copy = h.copy()
    var snap = List[HistogramCell]()
    for cell in h.occupied():
        snap.append(cell)
    for i in range(4096):
        assert_equal(h.count(i, Int.max - 3 - i), UInt64(i + 1))
        h.set_count(i, Int.max - 3 - i, 0)
        assert_true(h.capacity() <= max(8, 8 * len(h)))
    assert_equal(len(h), 0)
    assert_equal(h.capacity(), 8)
    assert_equal(len(copy), 4096)
    assert_equal(len(snap), 4096)
    for cell in snap:
        assert_equal(cell.count, UInt64(cell.row + 1))
        assert_equal(copy.count(cell.row, cell.column), cell.count)


def test_invalid_and_overflow() raises:
    var h = SparseHistogram2D(IntegerAxis(-1, 1), IntegerAxis(0, 1))
    h.fill(Int.min, Int.max, UInt64.max)
    with assert_raises():
        h.fill(Int.min, Int.max)
    for i in [Int.min, -2, 3, Int.max]:
        with assert_raises():
            _ = h.count(i, 0)
        with assert_raises():
            h.set_count(0, i, 1)
    assert_equal(len(h), 1)
    assert_equal(h.count(-1, 1), UInt64.max)
    h.set_count(-1, 1, 0)
    assert_equal(len(h), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
