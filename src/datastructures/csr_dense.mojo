"""Multiply compressed rows by many dense right-hand sides."""

from std.collections import Array, ImmSpan
from std.math import iota, isfinite
from std.sys import CompilationTarget
from .dense_matrix import MatrixError, MatrixView, _storage_size
from .sparse_matrix import CSRMatrix
from .csr_matmul import _check_product_width


trait DenseRows:
    """A read-only table of binary64 row blocks, stored or generated.

    Keep the dimensions and all values stable throughout one operation.
    Block and scalar reads must agree. Provide O(1) dimensions and
    O(width) or better block access.
    """

    def rows(self) -> Int:
        """Return the nonnegative row count."""
        ...

    def cols(self) -> Int:
        """Return the nonnegative column count."""
        ...

    def row_block[
        width: Int
    ](self, row: Int, col: Int) -> SIMD[.float64, width]:
        """Read width consecutive values starting at (row,col).

        The caller guarantees a live row and 0<=col<=cols()-width.
        Support width one and the requested product width.
        """
        ...


@fieldwise_init
struct _MatrixRows[o: ImmOrigin](DenseRows):
    var data: ImmSpan[Float64, Self.o]
    var m: Int
    var n: Int
    var offset: Int
    var r: Int
    var c: Int

    def rows(self) -> Int:
        return self.m

    def cols(self) -> Int:
        return self.n

    @inline(.always)
    def row_block[
        width: Int
    ](self, row: Int, col: Int) -> SIMD[.float64, width]:
        var pos = self.offset + row * self.r + col * self.c
        comptime if width == 1:
            return self.data[pos]
        else:
            # SAFETY: the caller passes a live block in one validated
            # MatrixView row. For a signed stride the vector of offsets
            # stays between its two valid endpoint addresses.
            var p = self.data.unsafe_ptr()
            if self.c == 1:
                return p.unsafe_load[width=width](pos)
            comptime if CompilationTarget.has_avx512f():
                var indexes = iota[.int, width](Int(0)) * self.c + pos
                return p.unsafe_gather[width=width](indexes)
            else:
                var block = SIMD[.float64, width](0)
                comptime for lane in range(width):
                    block[lane] = p.unsafe_load(pos + lane * self.c)
                return block


def _matrix_rows[
    o: Origin
](b: MatrixView[Float64, o]) -> _MatrixRows[ImmOrigin(o)] __accesses(imm o):
    return _MatrixRows(
        b._data.as_imm(),
        b.rows(),
        b.cols(),
        b._offset,
        b.row_stride(),
        b.col_stride(),
    )


def _validate[
    width: Int
](b: Some[DenseRows], rows: Int, n: Int) raises MatrixError:
    if n == 0:
        return
    for i in range(rows):
        var j = 0
        comptime if width > 1:
            while j <= n - width:
                if not isfinite(b.row_block[width](i, j)).reduce_and():
                    raise MatrixError.nonfinite_input()
                j += width
        while j < n:
            if not isfinite(b.row_block[1](i, j)):
                raise MatrixError.nonfinite_input()
            j += 1


@inline(.always)
def _product[
    width: Int, groups: Int
](
    a: CSRMatrix,
    b: Some[DenseRows],
    i: Int,
    j: Int,
    n: Int,
    mut dst: List[Float64],
) raises MatrixError:
    comptime V = SIMD[.float64, width]
    var sums = Array[V, groups](fill=V(0))
    for k in range(a._offsets[i], a._offsets[i + 1]):
        var row = a._columns[k]
        var x = V(a._values[k])
        comptime for g in range(groups):
            sums[g] = x.fma(b.row_block[width](row, j + width * g), sums[g])
    comptime for g in range(groups):
        if not isfinite(sums[g]).reduce_and():
            raise MatrixError.arithmetic_failure()
        # SAFETY: the caller provides an initialized destination row
        # of n scalars, and j+groups*width is at most n.
        dst.unsafe_ptr().unsafe_store[width=width](
            i * n + j + width * g, sums[g]
        )


def csr_dense[
    width: Int = 1
](a: CSRMatrix, b: Some[DenseRows]) raises MatrixError -> List[Float64]:
    """Return a fresh row-major m by n product. Preserve both inputs.

    Require matching inner dimension k, nonnegative sizes and output
    bytes representable by Int. Require every logical RHS value finite,
    including unused rows. A zero outer dimension gives an empty list.
    Use binary64 FMA in increasing stored column order from +0, and
    reject nonfinite results. Width 1, 2, 4, 8 or 16 across columns.
    O(1+n*(m+k+a.nnz())) work, O(width) scratch and m*n output.
    """
    _check_product_width[width]()
    var rows = b.rows()
    var n = b.cols()
    if rows < 0 or n < 0:
        raise MatrixError.invalid_shape()
    if a.cols() != rows:
        raise MatrixError.incompatible_shapes()
    var size = _storage_size(a.rows(), n)
    _validate[width](b, rows, n)
    var result = List[Float64](length=size, fill=0)
    if not size or not a.nnz():
        return result^
    for i in range(a.rows()):
        if a._offsets[i] == a._offsets[i + 1]:
            continue
        var j = 0
        comptime if width > 1:
            while j <= n - 4 * width:
                _product[width, 4](a, b, i, j, n, result)
                j += 4 * width
            while j <= n - width:
                _product[width, 1](a, b, i, j, n, result)
                j += width
        while j < n:
            _product[1, 1](a, b, i, j, n, result)
            j += 1
    return result^


def csr_dense[
    width: Int = 1
](a: CSRMatrix, b: MatrixView[Float64, _]) raises MatrixError -> List[
    Float64
] __accesses(imm b.origin):
    """Multiply by a borrowed dense matrix with either stride sign.

    Use the DenseRows overload's checks, ownership and bounds.
    Access only logical cells. Leave the backing storage untouched.
    """
    return csr_dense[width](a, _matrix_rows(b))
