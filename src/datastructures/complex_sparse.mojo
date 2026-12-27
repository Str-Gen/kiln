"""Canonical complex compressed rows and sparse products."""
from std.collections import ImmSpan
from std.complex import ComplexFloat64 as C
from std.math import isfinite
from std.sys import size_of
from .bounds import lower_bound
from .dense_matrix import MatrixError
from .sparse_matrix import CSRMatrix, SparseEntry, _csr_shape
from .packed_matrix import _complex_value


@fieldwise_init
struct ComplexSparseEntry(ImplicitlyCopyable):
    """One zero-based complex coordinate, checked on matrix construction."""

    var row: Int
    var col: Int
    var value: C


def _finite(z: C) -> Bool:
    return isfinite(z.re) and isfinite(z.im)


def _check_input(
    x: ImmSpan[C, _], expected: Int, output: Int
) raises MatrixError:
    if len(x) != expected:
        raise MatrixError.incompatible_shapes()
    if output > Int.max // size_of[C]():
        raise MatrixError.storage_bounds()
    for z in x:
        _complex_value(z, False)


struct ComplexCSRMatrix(Copyable, Movable):
    """Own canonical finite nonzeros, sorted by column in each row.

    Public operations preserve the matrix. Array views borrow until move,
    replacement or destruction. O(rows+nnz+1) storage and copy, O(1) move.
    """

    var _cols: Int
    var _offsets: List[Int]
    var _columns: List[Int]
    var _values: List[C]

    def __init__(out self, rows: Int, cols: Int) raises MatrixError:
        """Create a zero matrix of nonnegative dimensions in O(rows+1)."""
        _csr_shape(rows, cols)
        self._cols = cols
        self._offsets = List[Int](length=rows + 1, fill=0)
        self._columns = List[Int]()
        self._values = List[C]()

    def __init__(
        out self, rows: Int, cols: Int, entries: ImmSpan[ComplexSparseEntry, _]
    ) raises MatrixError:
        """Sum duplicates exactly per component, round once and omit zero.

        Copy n entries without retaining borrows. O(rows+1+n log(n+1))
        worst-case work and O(rows+1+n) temporary storage.
        """
        _csr_shape(rows, cols)
        var real = List[SparseEntry](capacity=len(entries))
        var imag = List[SparseEntry](capacity=len(entries))
        for e in entries:
            if e.row < 0 or e.row >= rows or e.col < 0 or e.col >= cols:
                raise MatrixError.index_out_of_bounds()
            _complex_value(e.value, False)
            if e.value.re != 0:
                real.append(SparseEntry(e.row, e.col, e.value.re))
            if e.value.im != 0:
                imag.append(SparseEntry(e.row, e.col, e.value.im))
        var a = CSRMatrix(rows, cols, real)
        var b = CSRMatrix(rows, cols, imag)
        self._cols = cols
        self._offsets = List[Int](capacity=rows + 1)
        self._columns = List[Int]()
        self._values = List[C]()
        self._offsets.append(0)
        var p = 0
        var q = 0
        for i in range(rows):
            var end_a = a.row_offsets()[i + 1]
            var end_b = b.row_offsets()[i + 1]
            while p < end_a or q < end_b:
                var j = a.column_indices()[p] if p < end_a else cols
                var k = b.column_indices()[q] if q < end_b else cols
                var x = Float64(0)
                var y = Float64(0)
                if j <= k:
                    x = a.values()[p]
                    p += 1
                if k <= j:
                    y = b.values()[q]
                    q += 1
                self._columns.append(min(j, k))
                self._values.append(C(x, y))
            self._offsets.append(len(self._values))

    def rows(self) -> Int:
        """Return the number of rows in O(1)."""
        return len(self._offsets) - 1

    def cols(self) -> Int:
        """Return the number of columns in O(1)."""
        return self._cols

    def nnz(self) -> Int:
        """Return the stored nonzero count in O(1)."""
        return len(self._values)

    def row_offsets(self) -> ImmSpan[Int, origin_of(self._offsets[0])]:
        """Borrow all row boundaries including the final count in O(1)."""
        return self._offsets[:]

    def column_indices(self) -> ImmSpan[Int, origin_of(self._columns[0])]:
        """Borrow column indices in O(1)."""
        return self._columns[:]

    def values(self) -> ImmSpan[C, origin_of(self._values[0])]:
        """Borrow the nonzero values aligned with the column indices in O(1)."""
        return self._values[:]

    def __getitem__(self, row: Int, col: Int) raises MatrixError -> C:
        """Read a cell in O(log(2+row nonzeros)) with checked indices."""
        if row < 0 or row >= self.rows() or col < 0 or col >= self._cols:
            raise MatrixError.index_out_of_bounds()
        var start = self._offsets[row]
        var stop = self._offsets[row + 1]
        var k = start + lower_bound(self._columns[start:stop], col)
        if k < stop and self._columns[k] == col:
            return self._values[k]
        return C(0)

    def matvec[
        width: Int = 1
    ](self, x: ImmSpan[C, _]) raises MatrixError -> List[C]:
        """Return Ax for a borrowed finite vector. Choose width 1, 2, 4 or 8.

        SIMD reduction order may affect low bits. Reject nonfinite results.
        O(rows+cols+nnz+1) work, O(width) scratch and independent output.
        """
        comptime assert width in (1, 2, 4, 8), "invalid complex row width"
        _check_input(x, self._cols, self.rows())
        var outp = List[C](capacity=self.rows())
        for i in range(self.rows()):
            var p = self._offsets[i]
            var stop = self._offsets[i + 1]
            var total = C(0)
            comptime if width > 1:
                comptime V = SIMD[.float64, width]
                var re = V(0)
                var im = V(0)
                while stop - p >= width:
                    var a = V(0)
                    var b = V(0)
                    var c = V(0)
                    var d = V(0)
                    comptime for j in range(width):
                        var z = self._values[p + j]
                        var v = x[self._columns[p + j]]
                        a[j] = z.re
                        b[j] = z.im
                        c[j] = v.re
                        d[j] = v.im
                    re += a * c - b * d
                    im += a * d + b * c
                    p += width
                total = C(re.reduce_add(), im.reduce_add())
            while p < stop:
                total = total + self._values[p] * x[self._columns[p]]
                p += 1
            if not _finite(total):
                raise MatrixError.arithmetic_failure()
            outp.append(total)
        return outp^

    def adjoint_matvec(self, x: ImmSpan[C, _]) raises MatrixError -> List[C]:
        """Return the conjugate transpose times x by scattering row products.

        O(rows+cols+nnz+1) time with constant scratch besides the owned
        result. Require finite inputs and sums. No dense matrix allocation.
        """
        _check_input(x, self.rows(), self._cols)
        var y = List[C](length=self._cols, fill=C(0))
        for i in range(self.rows()):
            for p in range(self._offsets[i], self._offsets[i + 1]):
                var j = self._columns[p]
                y[j] = y[j] + self._values[p].conj() * x[i]
                if not _finite(y[j]):
                    raise MatrixError.arithmetic_failure()
        return y^

    def matmul(self, other: Self) raises MatrixError -> Self:
        """Return canonical rows of the sparse product. Inputs may alias.

        Generate one rounded complex product per nonzero path. Sum their
        components exactly by coordinate and omit cancellations. Reject
        nonfinite products or sums. With P paths, O(rows+nnz+1+P log(P+1))
        time and O(rows+P+1) temporary storage, independent of output width.
        """
        if self._cols != other.rows():
            raise MatrixError.incompatible_shapes()
        var paths = 0
        for j in self._columns:
            var count = other._offsets[j + 1] - other._offsets[j]
            if count > Int.max // size_of[ComplexSparseEntry]() - paths:
                raise MatrixError.storage_bounds()
            paths += count
        var terms = List[ComplexSparseEntry](capacity=paths)
        for i in range(self.rows()):
            for p in range(self._offsets[i], self._offsets[i + 1]):
                var j = self._columns[p]
                for q in range(other._offsets[j], other._offsets[j + 1]):
                    var z = self._values[p] * other._values[q]
                    if not _finite(z):
                        raise MatrixError.arithmetic_failure()
                    terms.append(ComplexSparseEntry(i, other._columns[q], z))
        return Self(self.rows(), other._cols, terms)
