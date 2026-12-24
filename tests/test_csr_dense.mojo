from std.collections import ImmSpan
from std.math import inf, nan, iota
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    CSRMatrix,
    SparseEntry,
    MatrixView,
    DenseRows,
    csr_dense,
    csr_matvec,
    matmul_scalar,
)


def _compare(a: CSRMatrix, b: MatrixView[Float64, _]) raises:
    var x = List[Float64]()
    for i in range(a.rows()):
        for j in range(a.cols()):
            x.append(a[i, j])
    var m = MatrixView(ImmSpan(x), a.rows(), a.cols())
    var expected = matmul_scalar(m, b)
    for j in range(b.cols()):
        var v = List[Float64]()
        for k in range(b.rows()):
            v.append(b[k, j])
        var y = csr_matvec(a, v)
        for i in range(a.rows()):
            assert_equal(y[i], expected[i * b.cols() + j])
    comptime for w in [1, 2, 4, 8, 16]:
        assert_equal(csr_dense[w](a, b), expected)


def test_offset_and_strides() raises:
    for size in range(7):
        var entries = List[SparseEntry]()
        var m = (size + 3) % 7
        for i in range(m):
            for j in range(size):
                if (3 * i + j) % 5 < 3:
                    entries.append(
                        SparseEntry(i, j, Float64(i * 4 - j * 7 + 1))
                    )
        var a = CSRMatrix(m, size, entries)
        for n in range(20):
            var pitch = n + 3
            var data = List[Float64](
                length=size * pitch + 2, fill=nan[.float64]()
            )
            for i in range(size):
                for j in range(n):
                    data[1 + i * pitch + j] = Float64(i * j + 2 * i - 3 * j)
            var b = MatrixView(
                ImmSpan(data), size, n, offset=1, row_stride=pitch
            )
            _compare(a, b)
            if n and size:
                _compare(
                    a,
                    b.slice(size - 1, n - 1, size, n, row_step=-1, col_step=-1),
                )
                _compare(a, b.slice(0, 0, size, (n + 1) // 2, col_step=2))
                _compare(a, b.slice(0, n - 1, size, (n + 1) // 2, col_step=-2))
            var interleaved = List[Float64]()
            for i in range(n):
                for j in range(size):
                    interleaved.append(Float64(i * 11 + j))
            _compare(a, MatrixView(ImmSpan(interleaved), n, size).transpose())


@fieldwise_init
struct _Generated(DenseRows):
    var m: Int
    var n: Int

    def rows(self) -> Int:
        return self.m

    def cols(self) -> Int:
        return self.n

    def row_block[
        width: Int
    ](self, row: Int, col: Int) -> SIMD[.float64, width]:
        return iota[.float64, width](Float64(1 + row + col))


def test_generated_rhs() raises:
    var entries: List[SparseEntry] = [
        SparseEntry(0, 1, 3),
        SparseEntry(0, 5, -2),
    ]
    var a = CSRMatrix(2, 6, entries)
    for n in [0, 1, 7, 32, 55, 257]:
        var y = csr_dense[8](a, _Generated(6, n))
        assert_equal(len(y), 2 * n)
        for j in range(n):
            assert_equal(y[j], Float64(j - 6))
            assert_equal(y[n + j], 0)


def test_matrix_errors() raises:
    var entries: List[SparseEntry] = [SparseEntry(0, 1, 2)]
    var a = CSRMatrix(1, 2, entries)
    with assert_raises():
        _ = csr_dense(a, _Generated(1, 2))
    with assert_raises():
        _ = csr_dense(a, _Generated(2, -1))
    with assert_raises():
        _ = csr_dense(a, _Generated(2, Int.max))
    for pos in [0, 2, 15, 16, 22, 33]:
        var x = List[Float64](length=34, fill=1)
        x[pos] = nan[.float64]() if pos % 2 else inf[.float64]()
        var b = MatrixView(ImmSpan(x), 2, 17)
        with assert_raises():
            _ = csr_dense[8](a, b)
        with assert_raises():
            _ = csr_dense[8](CSRMatrix(0, 2), b)
        x[pos] = Float64.max_finite
        if pos >= 17:
            with assert_raises():
                _ = csr_dense[8](a, MatrixView(ImmSpan(x), 2, 17))


def test_explicit_fma() raises:
    var eps = Float64(1) / Float64(1 << 27)
    var entries: List[SparseEntry] = [
        SparseEntry(0, 0, -1),
        SparseEntry(0, 1, 1 + eps),
    ]
    var a = CSRMatrix(1, 2, entries)
    var data = List[Float64](length=38, fill=1)
    for i in range(19, 38):
        data[i] = 1 - eps
    var b = MatrixView(ImmSpan(data), 2, 19)
    _compare(a, b)
    for v in csr_dense[4](a, b):
        assert_equal(v, -eps * eps)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
