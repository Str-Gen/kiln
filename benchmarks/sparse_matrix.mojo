"""Canonicalization and reuse costs for sparse matrices."""

from std.benchmark import keep, black_box
from std.testing import assert_equal, assert_true
from std.collections import ImmSpan
from std.time import perf_counter_ns
from datastructures.sparse_matrix import _check_entries
from datastructures import (
    CSRMatrix,
    SparseEntry,
)
from timing import header, report


def _triples(n: Int, mode: Int, variant: Int) -> List[SparseEntry]:
    var rows = max(8, (n + 7) // 8)
    var cols = rows + 3
    var state = UInt64(20261222 + 17 * variant)
    var entries = List[SparseEntry](capacity=n)
    for k in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        var row = k // 8
        var col = row % (cols - 7) + k % 8
        var x = Float64(1 + Int(state >> 56)) / 8
        if mode == 1:
            row = Int((state >> 32) % UInt64(rows))
            col = Int((state >> 16) % UInt64(cols))
            x = Float64(Int(state >> 56) - 128) / 8
        elif mode == 2:
            row = Int((state >> 32) % UInt64(min(4, rows)))
            col = Int((state >> 16) % UInt64(min(5, cols)))
            x = Float64(Int(state >> 56) - 128) / 8
        elif mode == 3:
            col = row % (cols - 7) + (k % 8) // 2
            if k % 2:
                x = -entries[k - 1].value
        entries.append(SparseEntry(row, col, x))
    return entries^


def _check(matrix: CSRMatrix, entries: ImmSpan[SparseEntry, _]) raises:
    var model = Dict[Int, Float64]()
    var cols = matrix.cols()
    for item in entries:
        var key = item.row * cols + item.col
        model[key] = model.get(key, 0) + item.value
    var count = 0
    for key in model:
        var expected = model[key]
        assert_equal(matrix[key // cols, key % cols], expected)
        count += Int(expected != 0)
    assert_equal(count, matrix.nnz())
    var offsets = matrix.row_offsets()
    var columns = matrix.column_indices()
    var data = matrix.values()
    assert_equal(len(offsets), matrix.rows() + 1)
    assert_equal(offsets[0], 0)
    assert_equal(offsets[matrix.rows()], count)
    for i in range(matrix.rows()):
        var last = -1
        assert_true(offsets[i] <= offsets[i + 1])
        for k in range(offsets[i], offsets[i + 1]):
            var col = columns[k]
            assert_true(last < col and col < cols)
            assert_equal(data[k], model[i * cols + col])
            assert_true(data[k] != 0)
            last = col


def _consume(matrix: CSRMatrix) -> Int:
    keep(matrix.row_offsets())
    keep(matrix.column_indices())
    keep(matrix.values())
    var count = matrix.nnz()
    if not count:
        return 0
    return (
        count
        + matrix.column_indices()[count // 2]
        + Int(matrix.values()[count - 1] * 8)
    )


def _build(n: Int, mode: Int, work: StringSpan) raises:
    var a = _triples(n, mode, 0)
    var b = _triples(n, mode, 1)
    var rows = max(8, (n + 7) // 8)
    var cols = rows + 3
    _check(CSRMatrix(rows, cols, a), a)
    _check(CSRMatrix(rows, cols, b), b)
    var turns = max(2, min(4096, 65536 // n))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(turns):
            var data = Span(a) if i % 2 == 0 else Span(b)
            var matrix = CSRMatrix(rows, cols, black_box(data))
            checksum += _consume(matrix)
        var elapsed = perf_counter_ns() - start
        report(work, n, "scalar", sample, turns, elapsed, checksum)
        checksum = 0
        start = perf_counter_ns()
        for i in range(turns):
            var data = Span(a) if i % 2 == 0 else Span(b)
            checksum += Int(_check_entries(rows, cols, black_box(data)))
        elapsed = perf_counter_ns() - start
        report(work, n, "validation", sample, turns, elapsed, checksum)


def _swapped(a: CSRMatrix) -> List[SparseEntry]:
    var triples = List[SparseEntry](capacity=a.nnz())
    for i in range(a.rows()):
        for k in range(a.row_offsets()[i], a.row_offsets()[i + 1]):
            triples.append(SparseEntry(a.column_indices()[k], i, a.values()[k]))
    return triples^


def _transpose(n: Int, mode: Int, work: StringSpan) raises:
    var inputs = List[CSRMatrix]()
    var rows = max(8, (n + 7) // 8)
    for variant in range(2):
        var entries = _triples(n, mode, variant)
        var a = CSRMatrix(rows, rows + 3, entries)
        var swapped = _swapped(a)
        _check(a.transpose(), swapped)
        _check(CSRMatrix(a.cols(), a.rows(), swapped), swapped)
        _check(a.transpose().transpose(), entries)
        inputs.append(a^)
    var turns = max(2, min(4096, 65536 // n))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(turns):
            ref a = inputs[i % 2]
            keep(a)
            checksum += _consume(a.transpose())
        var elapsed = perf_counter_ns() - start
        report(work, n, "scalar", sample, turns, elapsed, checksum)
        checksum = 0
        start = perf_counter_ns()
        for i in range(turns):
            ref a = inputs[i % 2]
            keep(a)
            var swapped = _swapped(a)
            checksum += _consume(CSRMatrix(a.cols(), a.rows(), swapped))
        elapsed = perf_counter_ns() - start
        report(work, n, "rebuild", sample, turns, elapsed, checksum)


def _summands(
    a: CSRMatrix, b: CSRMatrix, alpha: Float64, beta: Float64
) -> List[SparseEntry]:
    # Only for the dyadic fixtures with exact individual products.
    var data = List[SparseEntry](capacity=a.nnz() + b.nnz())
    for i in range(a.rows()):
        for k in range(a.row_offsets()[i], a.row_offsets()[i + 1]):
            data.append(
                SparseEntry(i, a.column_indices()[k], alpha * a.values()[k])
            )
        for k in range(b.row_offsets()[i], b.row_offsets()[i + 1]):
            data.append(
                SparseEntry(i, b.column_indices()[k], beta * b.values()[k])
            )
    return data^


def _merge(n: Int, mode: Int, work: StringSpan) raises:
    var inputs = List[CSRMatrix]()
    var rows = max(8, (n + 7) // 8)
    var pattern = 0 if mode >= 3 else mode
    var exact = mode == 0 or mode == 2
    var alpha = Float64(0.625) if exact else Float64(1)
    var beta = Float64(-1.375) if exact else Float64(-1)
    for variant in range(2):
        var entries = _triples(n, pattern, variant)
        inputs.append(CSRMatrix(rows, rows + 3, entries))
    for variant in range(2):
        ref a = inputs[variant]
        ref b = inputs[variant if mode == 3 else 1 - variant]
        var terms = _summands(a, b, alpha, beta)
        _check(a.scaled_add(b, alpha, beta), terms)
        _check(a._merge[False](b, alpha, beta), terms)
        _check(CSRMatrix(a.rows(), a.cols(), terms), terms)
    var turns = max(2, min(4096, 32768 // n))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(turns):
            ref a = inputs[i % 2]
            ref b = inputs[i % 2 if mode == 3 else 1 - i % 2]
            keep(a)
            keep(b)
            checksum += _consume(a.scaled_add(b, alpha, beta))
        var elapsed = perf_counter_ns() - start
        report(work, n, "scalar", sample, turns, elapsed, checksum)
        checksum = 0
        start = perf_counter_ns()
        for i in range(turns):
            ref a = inputs[i % 2]
            ref b = inputs[i % 2 if mode == 3 else 1 - i % 2]
            keep(a)
            keep(b)
            var terms = _summands(a, b, alpha, beta)
            checksum += _consume(CSRMatrix(a.rows(), a.cols(), terms))
        elapsed = perf_counter_ns() - start
        report(work, n, "rebuild", sample, turns, elapsed, checksum)
        checksum = 0
        start = perf_counter_ns()
        for i in range(turns):
            ref a = inputs[i % 2]
            ref b = inputs[i % 2 if mode == 3 else 1 - i % 2]
            keep(a)
            keep(b)
            checksum += _consume(a._merge[False](b, alpha, beta))
        elapsed = perf_counter_ns() - start
        report(work, n, "bins", sample, turns, elapsed, checksum)


def main() raises:
    header()
    for n in [7, 63, 511, 4095, 32767]:
        _build(n, 0, "csr-build-ordered")
        _build(n, 1, "csr-build-scattered")
        _build(n, 2, "csr-build-skew")
        _build(n, 3, "csr-build-cancel")
    for n in [7, 63, 511, 4095, 32767]:
        _transpose(n, 0, "csr-transpose-ordered")
        _transpose(n, 1, "csr-transpose-scattered")
        _transpose(n, 2, "csr-transpose-skew")
        _transpose(n, 3, "csr-transpose-cancel")
    for n in [7, 63, 511, 4095, 32767]:
        _merge(n, 0, "csr-merge-ordered")
        _merge(n, 1, "csr-merge-scattered")
        _merge(n, 2, "csr-merge-skew")
        _merge(n, 3, "csr-merge-cancel")
        _merge(n, 4, "csr-merge-unit")
