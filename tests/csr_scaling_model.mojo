"""Build independent scaling inputs and verify canonical compressed rows."""

from std.testing import assert_equal
from std.math import nan
from std.collections import ImmSpan
from datastructures import (
    CSRMatrix,
    SparseEntry,
    SparseVectorEntry,
    SparseVector,
)


def matrix(m: Int, n: Int) raises -> CSRMatrix:
    var entries = List[SparseEntry]()
    for i in range(m):
        for j in range(n):
            var v = (i * 41 + j * 7 + 3) % 23
            if (i + j * 3) % 7 != 2 and i % 9 != 3:
                entries.append(SparseEntry(i, j, Float64(v - 11) / 8))
    return CSRMatrix(m, n, entries)


def coefficients(
    n: Int,
) raises -> Tuple[List[Float64], SparseVector, CSRMatrix]:
    var raw = List[Float64](length=n + 2, fill=nan[.float64]())
    var entries = List[SparseVectorEntry]()
    var diagonal = List[SparseEntry]()
    for i in range(n):
        var v = Float64((i * 3 + 2) % 7 - 3) / 4
        raw[i + 1] = v
        if v != 0:
            entries.append(SparseVectorEntry(i, v))
            diagonal.append(SparseEntry(i, i, v))
    return raw^, SparseVector(n, entries), CSRMatrix(n, n, diagonal)


def verify[
    rows: Bool
](a: CSRMatrix, factors: ImmSpan[Float64, _], c: CSRMatrix) raises:
    assert_equal(c.rows(), a.rows())
    assert_equal(c.cols(), a.cols())
    var count = 0
    for i in range(a.rows()):
        assert_equal(c.row_offsets()[i], count)
        for j in range(a.cols()):
            var v = a[i, j] * factors[i if rows else j]
            assert_equal(c[i, j], v)
            if v != 0:
                assert_equal(c.column_indices()[count], j)
                assert_equal(c.values()[count], v)
                count += 1
    assert_equal(c.row_offsets()[a.rows()], count)
    assert_equal(c.nnz(), count)
