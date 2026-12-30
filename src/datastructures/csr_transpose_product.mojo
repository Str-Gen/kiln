"""Apply transposed compressed rows without a second sparse matrix."""

from std.collections import Array, ImmSpan
from std.math import isfinite
from .dense_matrix import MatrixView, MatrixError
from .csr_dense import DenseRows, _matrix_rows, _validate
from .csr_matmul import _check_product_width
from .csr_transform import _check_factors
from .sparse_matrix import CSRMatrix


def _result_count(n: Int, p: Int) raises MatrixError -> Int:
    if n and p > Int.max // 8 // n:
        raise MatrixError.storage_bounds()
    return n * p


def _check_result[width: Int](result: ImmSpan[Float64, _]) raises MatrixError:
    # A nonfinite accumulator cannot become finite in a later FMA
    # with finite inputs. It suffices to check final values.
    var j = 0
    comptime for w in [width, 1]:
        while len(result) - j >= w:
            # SAFETY: all w results have been initialized and are in range.
            if not isfinite(
                result.unsafe_ptr().unsafe_load[width=w](j)
            ).reduce_and():
                raise MatrixError.arithmetic_failure()
            j += w


def csr_transpose_matvec[
    width: Int = 1
](a: CSRMatrix, x: ImmSpan[Float64, _]) raises MatrixError -> List[Float64]:
    """Own Aᵀx, using binary64 FMA in increasing row order from +0.

    Require one finite x per row, even an empty one. Reject unrepresentable
    output storage or nonfinite arithmetic. Empty columns yield +0.
    O(1+rows+cols+nnz) work, O(width) scratch and one result per column.
    Width 1, 2, 4, 8 or 16. Both inputs remain unchanged.
    """
    if len(x) != a.rows():
        raise MatrixError.incompatible_shapes()
    var size = _result_count(a.cols(), 1)
    _check_factors[width](x, a.rows())
    var result = List[Float64](length=size, fill=0)
    if not a.nnz():
        return result^
    var dst = result.unsafe_ptr()
    for i in range(a.rows()):
        var k = a._offsets[i]
        var end = a._offsets[i + 1]
        comptime if width > 1:
            var weight = SIMD[.float64, width](x[i])
            while end - k >= width:
                # SAFETY: the source block is within this row. Its columns
                # are unique and in range, hence no conflicting lanes.
                var values = a._values.unsafe_ptr().unsafe_load[width=width](k)
                var first = a._columns[k]
                if a._columns[k + width - 1] - first == width - 1:
                    var y = dst.unsafe_load[width=width](first)
                    dst.unsafe_store[width=width](first, values.fma(weight, y))
                else:
                    var cols = a._columns.unsafe_ptr().unsafe_load[width=width](
                        k
                    )
                    var y = dst.unsafe_gather[width=width](cols)
                    dst.unsafe_scatter[width=width](cols, values.fma(weight, y))
                k += width
        while k < end:
            var j = a._columns[k]
            result[j] = a._values[k].fma(x[i], result[j])
            k += 1
    _check_result[width](result)
    return result^


@inline(.always)
def _update_tile[
    width: Int, groups: Int
](
    a: CSRMatrix,
    b: Some[DenseRows],
    i: Int,
    j: Int,
    p: Int,
    mut result: List[Float64],
):
    comptime V = SIMD[.float64, width]
    var tile = Array[V, groups](fill=V(0))
    comptime for g in range(groups):
        tile[g] = b.row_block[width](i, j + g * width)
    var dst = result.unsafe_ptr()
    for k in range(a._offsets[i], a._offsets[i + 1]):
        var start = a._columns[k] * p + j
        var x = V(a._values[k])
        comptime for g in range(groups):
            # SAFETY: a valid column picks a result row. The caller
            # bounds j + groups*width by p, so all blocks fit.
            var pos = start + g * width
            var y = dst.unsafe_load[width=width](pos)
            dst.unsafe_store[width=width](pos, x.fma(tile[g], y))


def csr_transpose_dense[
    width: Int = 1
](a: CSRMatrix, b: Some[DenseRows]) raises MatrixError -> List[Float64]:
    """Own AᵀB in row-major order for A m by n and B m by p.

    Validate shapes, result storage and all logical B cells. Require
    finite inputs and results. Use binary64 FMA from +0 by increasing
    source row, skipping absent entries. Empty output axes give an empty
    list. O(1+m+(m+n+nnz)*p) work, O(width) scratch and n*p result cells.
    Width 1, 2, 4, 8 or 16. Preserve both inputs, which may alias.
    """
    _check_product_width[width]()
    var m = b.rows()
    var p = b.cols()
    if m < 0 or p < 0:
        raise MatrixError.invalid_shape()
    if m != a.rows():
        raise MatrixError.incompatible_shapes()
    var size = _result_count(a.cols(), p)
    _validate[width](b, m, p)
    var result = List[Float64](length=size, fill=0)
    if not size or not a.nnz():
        return result^
    for i in range(m):
        if a._offsets[i] == a._offsets[i + 1]:
            continue
        var j = 0
        comptime for w in [width, 1]:
            comptime for g in [4, 2, 1]:
                while p - j >= w * g:
                    _update_tile[w, g](a, b, i, j, p, result)
                    j += w * g
    _check_result[width](result)
    return result^


def csr_transpose_dense[
    width: Int = 1
](a: CSRMatrix, b: MatrixView[Float64, _]) raises MatrixError -> List[
    Float64
] __accesses(imm b.origin):
    """Apply the DenseRows operation to a borrowed view of either stride sign.

    Use the same checks, output order and bounds. Ignore backing padding.
    """
    return csr_transpose_dense[width](a, _matrix_rows(b))
