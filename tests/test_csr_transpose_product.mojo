"""Transposed products with a direct scalar FMA and explicit transpose."""

from std.collections import ImmSpan
from std.math import inf, nan, ldexp, iota
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    CSRMatrix,
    SparseEntry,
    DenseRows,
    MatrixView,
    MatrixError,
    csr_dense,
    csr_matvec,
    csr_transpose_dense,
    csr_transpose_matvec,
)
from csr_scaling_model import matrix


def _check(a: CSRMatrix, b: MatrixView[Float64, _]) raises:
    var t = a.transpose()
    var expected = List[Float64]()
    for j in range(a.cols()):
        for k in range(b.cols()):
            var total = Float64(0)
            for i in range(a.rows()):
                if a[i, j] != 0:
                    total = a[i, j].fma(b[i, k], total)
            expected.append(total)
    assert_equal(csr_dense(t, b), expected)
    comptime for w in [1, 2, 4, 8, 16]:
        assert_equal(csr_transpose_dense[w](a, b), expected)
    for k in range(min(b.cols(), 3)):
        var x = List[Float64]()
        for i in range(a.rows()):
            x.append(b[i, k])
        var y = csr_matvec(t, x)
        for j in range(a.cols()):
            assert_equal(y[j], expected[j * b.cols() + k])
        comptime for w in [1, 2, 4, 8, 16]:
            assert_equal(csr_transpose_matvec[w](a, x), y)


def test_padded_signed_and_empty() raises:
    for m in [0, 1, 3, 8]:
        for n in [0, 1, 2, 9, 37]:
            var a = matrix(m, n)
            for p in [0, 1, 2, 3, 7, 8, 9, 15, 16, 17, 33]:
                var pitch = p + 3
                var x = List[Float64](
                    length=m * pitch + 2, fill=nan[.float64]()
                )
                for i in range(m):
                    for j in range(p):
                        x[1 + pitch * i + j] = Float64(2 * i - 3 * j + 1) / 7
                var b = MatrixView(ImmSpan(x), m, p, offset=1, row_stride=pitch)
                _check(a, b)
                if p and m:
                    _check(
                        a,
                        b.slice(
                            m - 1,
                            p - 1,
                            m,
                            (p + 1) // 2,
                            row_step=-1,
                            col_step=-2,
                        ),
                    )


@fieldwise_init
struct Generated(DenseRows):
    var m: Int
    var p: Int

    def rows(self) -> Int:
        return self.m

    def cols(self) -> Int:
        return self.p

    def row_block[
        width: Int
    ](self, row: Int, col: Int) -> SIMD[.float64, width]:
        return iota[.float64, width](Float64(1 + row + col))


def test_generated_rhs_and_alias() raises:
    var a = matrix(8, 19)
    for p in [0, 1, 2, 3, 9, 33, 65]:
        var b = Generated(a.rows(), p)
        var expected = csr_dense(a.transpose(), b)
        comptime for w in [1, 2, 4, 8, 16]:
            assert_equal(csr_transpose_dense[w](a, b), expected)
    var x = a.values()[:8]
    assert_equal(csr_transpose_matvec[8](a, x), csr_matvec(a.transpose(), x))
    _check(a, MatrixView(a.values(), 8, 3))


def test_fma_sequence_and_signed_zero() raises:
    var data = List[SparseEntry]()
    var gap = ldexp(Float64(1), -27)
    for j in range(35):
        data.append(SparseEntry(0, j, -1))
        data.append(SparseEntry(1, j, 1 + gap))
    var a = CSRMatrix(2, 36, data)
    var x: List[Float64] = [1, 1 - gap]
    var b = List[Float64](length=70, fill=1)
    for j in range(35):
        b[35 + j] = 1 - gap
    var view = MatrixView(ImmSpan(b), 2, 35)
    comptime for w in [1, 2, 4, 8, 16]:
        var y = csr_transpose_matvec[w](a, x)
        var z = csr_transpose_dense[w](a, view)
        for i in range(35):
            assert_equal(y[i], -gap * gap)
            for j in range(35):
                assert_equal(z[i * 35 + j], -gap * gap)
        assert_equal(bitcast[.uint64](y[35]), UInt64(0))
        assert_equal(bitcast[.uint64](z[35 * 35]), UInt64(0))


def test_rejections_and_nonfinite_results() raises:
    var a = CSRMatrix(3, Int.max)
    var v: List[Float64] = [0, 0, 0]
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = csr_transpose_matvec(a, ImmSpan(v)[:2])
    with assert_raises(error=MatrixError.storage_bounds()):
        _ = csr_transpose_matvec(a, v)
    with assert_raises(error=MatrixError.storage_bounds()):
        _ = csr_transpose_dense(a, Generated(3, 2))
    with assert_raises(error=MatrixError.invalid_shape()):
        _ = csr_transpose_dense(a, Generated(3, -1))
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = csr_transpose_dense(a, Generated(4, 2))
    assert_equal(len(csr_transpose_dense(a, Generated(3, 0))), 0)
    var entries = List[SparseEntry]()
    for i in range(19):
        entries.append(SparseEntry(0, i, ldexp(Float64(1), 1023)))
        entries.append(SparseEntry(1, i, ldexp(Float64(1), 1023)))
    var big = CSRMatrix(3, 19, entries)
    var values = List[Float64](length=51, fill=1)
    comptime for w in [1, 2, 4, 8, 16]:
        values[50] = inf[.float64]()
        with assert_raises(error=MatrixError.nonfinite_input()):
            _ = csr_transpose_dense[w](big, MatrixView(ImmSpan(values), 3, 17))
        with assert_raises(error=MatrixError.nonfinite_input()):
            _ = csr_transpose_dense[w](
                CSRMatrix(3, 0), MatrixView(ImmSpan(values), 3, 17)
            )
        with assert_raises(error=MatrixError.nonfinite_input()):
            _ = csr_transpose_matvec[w](big, ImmSpan(values)[48:])
        values[50] = 1
        with assert_raises(error=MatrixError.arithmetic_failure()):
            _ = csr_transpose_matvec[w](big, ImmSpan(values)[1:4])
        with assert_raises(error=MatrixError.arithmetic_failure()):
            _ = csr_transpose_dense[w](big, MatrixView(ImmSpan(values), 3, 17))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
