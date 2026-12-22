"""Dense models for compressed and banded storage."""

from std.testing import TestSuite, assert_equal, assert_raises
from std.memory import bitcast
from std.math import inf, nan, ldexp
from std.collections import ImmSpan
from datastructures import (
    CSRMatrix,
    SparseEntry,
    MatrixError,
)


def _check(
    a: CSRMatrix, rows: Int, cols: Int, dense: ImmSpan[Float64, _]
) raises:
    assert_equal(a.rows(), rows)
    assert_equal(a.cols(), cols)
    var offsets = a.row_offsets()
    var columns = a.column_indices()
    var values = a.values()
    assert_equal(len(offsets), rows + 1)
    assert_equal(len(columns), a.nnz())
    assert_equal(len(values), a.nnz())
    var k = 0
    assert_equal(offsets[0], k)
    for i in range(rows):
        for j in range(cols):
            var x = dense[i * cols + j]
            assert_equal(a[i, j], x)
            if x != 0:
                assert_equal(columns[k], j)
                assert_equal(values[k], x)
                k += 1
        assert_equal(offsets[i + 1], k)
    assert_equal(a.nnz(), k)


def _fixture(
    rows: Int, cols: Int, count: Int, mut state: UInt64
) -> Tuple[List[SparseEntry], List[Float64]]:
    var entries = List[SparseEntry]()
    var dense = List[Float64](length=rows * cols, fill=0)
    if rows and cols:
        for i in range(count):
            state = state * 6364136223846793005 + 1442695040888963407
            var r = Int(state >> 48) % rows
            var c = Int((state >> 32) & 65535) % cols
            var v = Float64(Int((state >> 16) % 17) - 8) / 4
            entries.append(SparseEntry(r, c, v))
            dense[r * cols + c] += v
            if i % 5 == 0:
                entries.append(SparseEntry(r, c, -v))
                dense[r * cols + c] -= v
    return entries^, dense^


def test_csr_dense_model_and_order() raises:
    var state = UInt64(20261222)
    for rows in range(10):
        for cols in range(12):
            for count in [0, 1, 7, 61, 511]:
                var (entries, dense) = _fixture(rows, cols, count, state)
                var a = CSRMatrix(rows, cols, entries)
                _check(a, rows, cols, dense)
                var totals = Dict[Int, Float64]()
                for item in entries:
                    var key = item.row * cols + item.col
                    totals[key] = totals.get(key, 0) + item.value
                var keys = List[Int]()
                for key in totals:
                    assert_equal(a[key // cols, key % cols], totals[key])
                    if totals[key] != 0:
                        keys.append(key)
                sort(keys)
                var direct = List[Int]()
                for i in range(rows):
                    for k in range(a.row_offsets()[i], a.row_offsets()[i + 1]):
                        direct.append(i * cols + a.column_indices()[k])
                assert_equal(keys, direct)
                entries.reverse()
                _check(CSRMatrix(rows, cols, entries), rows, cols, dense)


def test_csr_ownership_and_empty_axes() raises:
    var entries: List[SparseEntry] = [
        SparseEntry(2, 1, 3),
        SparseEntry(0, 1, -0.0),
        SparseEntry(2, 1, -2),
    ]
    var a = CSRMatrix(4, 3, entries)
    assert_equal(entries[0].row, 2)
    entries[0].value = 9
    var b = a.copy()
    assert_equal(b[2, 1], Float64(1))
    assert_equal(a.nnz(), 1)
    assert_equal(bitcast[.uint64](a[0, 1]), UInt64(0))
    assert_equal(CSRMatrix(0, Int.max).row_offsets()[0], 0)
    assert_equal(CSRMatrix(5, 0).row_offsets()[5], 0)
    entries = [SparseEntry(0, Int.max - 1, 4)]
    assert_equal(CSRMatrix(1, Int.max, entries)[0, Int.max - 1], Float64(4))


def test_csr_reduction_once() raises:
    var tiny = bitcast[.float64](UInt64(1))
    var peak = bitcast[.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    for residual in [tiny, -tiny, Float64(1), -peak, peak]:
        var entries = List[SparseEntry]()
        for x in [peak, peak, residual, -peak, -peak]:
            entries.append(SparseEntry(0, 0, x))
        for _ in range(5):
            assert_equal(CSRMatrix(1, 1, entries)[0, 0], residual)
            var back = entries.pop()
            entries.insert(0, back)
    var half = ldexp(Float64(1), -53)
    for k in range(8):
        var values = List[SparseEntry]()
        values.append(SparseEntry(0, 0, 1))
        for _ in range(k):
            values.append(SparseEntry(0, 0, half))
        var expected = Float64(1) + Float64(k) * half
        assert_equal(CSRMatrix(1, 1, values)[0, 0], expected)
    var huge: List[SparseEntry] = [
        SparseEntry(0, 0, peak),
        SparseEntry(0, 0, peak),
    ]
    with assert_raises(error=MatrixError.arithmetic_failure()):
        _ = CSRMatrix(1, 1, huge)


def test_csr_reject_invalid() raises:
    with assert_raises(error=MatrixError.invalid_shape()):
        _ = CSRMatrix(-1, 0)
    with assert_raises(error=MatrixError.invalid_shape()):
        _ = CSRMatrix(0, -1)
    with assert_raises(error=MatrixError.storage_bounds()):
        _ = CSRMatrix(Int.max // 8, 1)
    var a = CSRMatrix(3, 5)
    for i in [-1, 3, Int.max, Int.min]:
        var bad: List[SparseEntry] = [SparseEntry(i, 1, 0)]
        with assert_raises(error=MatrixError.index_out_of_bounds()):
            _ = CSRMatrix(3, 5, bad)
        with assert_raises(error=MatrixError.index_out_of_bounds()):
            _ = a[i, 0]
    for j in [-1, 5, Int.max, Int.min]:
        var bad: List[SparseEntry] = [SparseEntry(1, j, -1)]
        with assert_raises(error=MatrixError.index_out_of_bounds()):
            _ = CSRMatrix(3, 5, bad)
        with assert_raises(error=MatrixError.index_out_of_bounds()):
            _ = a[1, j]
    for value in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        var bad: List[SparseEntry] = [
            SparseEntry(1, 1, 1),
            SparseEntry(0, 0, value),
        ]
        with assert_raises(error=MatrixError.nonfinite_input()):
            _ = CSRMatrix(3, 5, bad)


def test_csr_transpose_dense_and_round_trip() raises:
    var state = UInt64(20261222)
    for rows in range(13):
        for cols in range(14):
            for count in [0, 7, 37, 173]:
                var (entries, dense) = _fixture(rows, cols, count, state)
                var a = CSRMatrix(rows, cols, entries)
                var b = a.transpose()
                var model = List[Float64]()
                for j in range(cols):
                    for i in range(rows):
                        model.append(dense[i * cols + j])
                _check(b, cols, rows, model)
                _check(b.transpose(), rows, cols, dense)
                _check(a, rows, cols, dense)


def test_csr_transpose_long_column() raises:
    var entries = List[SparseEntry]()
    for k in range(1025):
        entries.append(SparseEntry(2 * k, 4, Float64(k + 1)))
    var a = CSRMatrix(2050, 9, entries)
    var b = a.transpose()
    assert_equal(b.nnz(), 1025)
    for j in range(10):
        assert_equal(b.row_offsets()[j], 0 if j <= 4 else 1025)
    for k in range(1025):
        assert_equal(b.column_indices()[k], 2 * k)
        assert_equal(b.values()[k], Float64(k + 1))
    with assert_raises(error=MatrixError.storage_bounds()):
        _ = CSRMatrix(1, Int.max).transpose()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
