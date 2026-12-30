"""Left diagonal products, sparse weights, underflow and validation order."""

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
    csr_scale_rows,
    csr_matmul,
)
from csr_scaling_model import matrix, coefficients, verify


def test_dense_and_sparse_rows() raises:
    for m in [0, 1, 2, 8, 19]:
        var (raw, sparse, diag) = coefficients(m)
        var weights = ImmSpan(raw)[1 : m + 1]
        for n in [0, 1, 3, 7, 8, 9, 15, 16, 17, 35, 67]:
            var a = matrix(m, n)
            verify[True](a, weights, csr_matmul(diag, a))
            comptime for w in [1, 2, 4, 8, 16]:
                verify[True](a, weights, csr_scale_rows[w](a, weights))
                verify[True](a, weights, csr_scale_rows[w](a, sparse))


def test_underflow_and_aliases() raises:
    var tiny = bitcast[.float64](UInt64(1))
    var data = List[SparseEntry]()
    for j in range(35):
        data.append(SparseEntry(1, j, -tiny if j % 3 == 0 else Float64(2 + j)))
    var a = CSRMatrix(3, 35, data)
    var factors: List[Float64] = [0.0, 0.5, -0.0]
    comptime for w in [1, 2, 4, 8, 16]:
        var result = csr_scale_rows[w](a, factors)
        assert_equal(result.nnz(), 23)
        verify[True](a, factors, result)
        verify[True](a, a.values()[:3], csr_scale_rows[w](a, a.values()[:3]))
    assert_equal(a.nnz(), 35)


def test_errors_before_computation() raises:
    var hi = ldexp(Float64(1), 1023)
    var entries: List[SparseEntry] = [SparseEntry(0, 0, hi)]
    var a = CSRMatrix(17, 1, entries)
    var x = List[Float64](length=17, fill=2)
    x[16] = inf[.float64]()
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = csr_scale_rows(a, ImmSpan(x)[1:])
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = csr_scale_rows(a, SparseVector(16))
    comptime for w in [1, 2, 4, 8, 16]:
        for bad in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
            x[16] = bad
            with assert_raises(error=MatrixError.nonfinite_input()):
                _ = csr_scale_rows[w](a, x)
            with assert_raises(error=MatrixError.nonfinite_input()):
                _ = csr_scale_rows[w](CSRMatrix(17, 0), x)
        x[16] = 0
        with assert_raises(error=MatrixError.arithmetic_failure()):
            _ = csr_scale_rows[w](a, x)
        var f: List[SparseVectorEntry] = [SparseVectorEntry(0, -2)]
        with assert_raises(error=MatrixError.arithmetic_failure()):
            _ = csr_scale_rows[w](a, SparseVector(17, f))
        assert_equal(csr_scale_rows[w](a, SparseVector(17)).nnz(), 0)
    assert_equal(a[0, 0], hi)


def test_overflow_inside_full_blocks() raises:
    for position in range(19):
        var entries = List[SparseEntry]()
        for j in range(19):
            var x = ldexp(Float64(1), 1023) if j == position else Float64(1)
            entries.append(SparseEntry(0, j, x))
        var a = CSRMatrix(1, 19, entries)
        var weights: List[Float64] = [-2]
        comptime for w in [1, 2, 4, 8, 16]:
            with assert_raises(error=MatrixError.arithmetic_failure()):
                _ = csr_scale_rows[w](a, weights)
        assert_equal(a.nnz(), 19)


def test_very_wide_sparse_shape() raises:
    var entries: List[SparseEntry] = [
        SparseEntry(0, Int.max - 1, 2),
        SparseEntry(4, 17, -3),
    ]
    var a = CSRMatrix(7, Int.max, entries)
    var f: List[SparseVectorEntry] = [SparseVectorEntry(4, 10)]
    var b = csr_scale_rows(a, SparseVector(7, f))
    assert_equal(b.nnz(), 1)
    assert_equal(b.cols(), Int.max)
    assert_equal(b[4, 17], -30.0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
