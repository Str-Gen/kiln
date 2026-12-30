"""Column scaling against right products, transposed rows and long gaps."""

from std.testing import TestSuite, assert_equal, assert_raises
from std.math import inf, nan, ldexp
from std.memory import bitcast
from std.collections import ImmSpan
from datastructures import (
    CSRMatrix,
    MatrixError,
    SparseEntry,
    SparseVector,
    SparseVectorEntry,
    csr_scale_columns,
    csr_scale_rows,
    csr_matmul,
)
from csr_scaling_model import matrix, coefficients, verify


def test_dense_sparse_and_transposed() raises:
    for n in [0, 1, 2, 7, 8, 15, 16, 19, 33, 65]:
        var (raw, sparse, diag) = coefficients(n)
        var v = ImmSpan(raw)[1 : n + 1]
        for m in [0, 1, 2, 7, 19]:
            var a = matrix(m, n)
            verify[False](a, v, csr_matmul(a, diag))
            verify[False](
                a, v, csr_scale_rows(a.transpose(), sparse).transpose()
            )
            comptime for w in [1, 2, 4, 8, 16]:
                verify[False](a, v, csr_scale_columns[w](a, v))
                verify[False](a, v, csr_scale_columns[w](a, sparse))


def test_matching_supports_and_underflow() raises:
    var data = List[SparseEntry]()
    var pairs = List[SparseVectorEntry]()
    var tiny = bitcast[.float64](UInt64(1))
    var weights = List[Float64](length=205, fill=0)
    for i in range(67):
        var j = 3 * i + 2
        data.append(SparseEntry(0, j, -tiny if i % 5 == 1 else Float64(i + 1)))
        weights[j] = -0.5 if i % 3 == 0 else 0.5
        pairs.append(SparseVectorEntry(j, weights[j]))
    var a = CSRMatrix(2, 205, data)
    var v = SparseVector(205, pairs)
    comptime for w in [1, 2, 4, 8, 16]:
        var b = csr_scale_columns[w](a, v)
        assert_equal(b.nnz(), 53)
        verify[False](a, weights, b)
        verify[False](a, weights, csr_scale_columns[w](a, weights))
    assert_equal(a.nnz(), 67)


def test_skewed_supports() raises:
    var data = List[SparseEntry]()
    var pairs = List[SparseVectorEntry]()
    for i in range(4097):
        data.append(SparseEntry(0, 2 * i, Float64(i + 1)))
        pairs.append(SparseVectorEntry(100000 + i * 3, Float64(i + 1)))
    data.append(SparseEntry(0, Int.max - 1, 2))
    data.append(SparseEntry(3, 104500, -2))
    data.append(SparseEntry(3, 104501, 7))
    data.append(SparseEntry(4, Int.max - 1, 4))
    pairs.append(SparseVectorEntry(Int.max - 1, 9))
    var a = CSRMatrix(5, Int.max, data)
    var v = SparseVector(Int.max, pairs)
    comptime for w in [1, 2, 4, 8, 16]:
        var c = csr_scale_columns[w](a, v)
        assert_equal(c.nnz(), 3)
        assert_equal(c[0, Int.max - 1], 18.0)
        assert_equal(c[3, 104500], -3002.0)
        assert_equal(c[4, Int.max - 1], 36.0)
        assert_equal(csr_scale_columns[w](a, SparseVector(Int.max)).nnz(), 0)


def test_errors_and_aliases() raises:
    var dense = List[Float64](length=35, fill=2)
    var entries = List[SparseEntry]()
    var pairs = List[SparseVectorEntry]()
    for i in range(35):
        entries.append(
            SparseEntry(0, i, ldexp(Float64(1), 1023) if i == 12 else 1)
        )
        pairs.append(SparseVectorEntry(i, -2))
    var a = CSRMatrix(1, 35, entries)
    var sparse = SparseVector(35, pairs)
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = csr_scale_columns(a, SparseVector(36))
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = csr_scale_columns(a, ImmSpan(dense)[1:])
    comptime for w in [1, 2, 4, 8, 16]:
        dense[34] = nan[.float64]()
        with assert_raises(error=MatrixError.nonfinite_input()):
            _ = csr_scale_columns[w](a, dense)
        dense[34] = inf[.float64]()
        with assert_raises(error=MatrixError.nonfinite_input()):
            _ = csr_scale_columns[w](CSRMatrix(0, 35), dense)
        dense[34] = 2
        with assert_raises(error=MatrixError.arithmetic_failure()):
            _ = csr_scale_columns[w](a, dense)
        with assert_raises(error=MatrixError.arithmetic_failure()):
            _ = csr_scale_columns[w](a, sparse)
        var b = matrix(9, 35)
        verify[False](
            b, b.values()[:35], csr_scale_columns[w](b, b.values()[:35])
        )
    assert_equal(a.nnz(), 35)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
