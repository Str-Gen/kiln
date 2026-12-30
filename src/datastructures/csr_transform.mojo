"""Diagonals and structure-preserving operations on compressed rows."""

from std.bit import count_trailing_zeros
from std.collections import ImmSpan
from std.math import isfinite
from ._lane_mask import _lane_mask
from .csr_matmul import _check_product_width, _emit
from .dense_matrix import MatrixError
from .sparse_matrix import CSRMatrix
from .sparse_vector import SparseVector


def csr_diagonal(
    a: CSRMatrix, offset: Int = 0
) raises MatrixError -> SparseVector:
    """Own the diagonal whose column minus row is offset.

    Start at the top or left edge. Empty axes and offsets outside
    the rectangle give length zero. Absent entries are implicit zeros.
    Preserve a. For d diagonal positions and r_i stored entries in
    their rows, take O(1+d+sum(log(1+r_i))) time and O(1) scratch
    plus O(1+stored diagonal entries) result space.
    """
    # Test the range before negating. The column count may be Int.max.
    if offset <= -a.rows() or offset >= a.cols():
        return SparseVector(0)
    var row = max(-offset, 0)
    var col = max(offset, 0)
    var length = min(a.rows() - row, a.cols() - col)
    var result = SparseVector(length)
    if a._offsets[row] == a._offsets[row + length]:
        return result^
    for i in range(length):
        var value = a[row + i, col + i]
        if value != 0:
            result._indices.append(i)
            result._values.append(value)
    return result^


def _check_factors[
    width: Int
](factors: ImmSpan[Float64, _], size: Int) raises MatrixError:
    _check_product_width[width]()
    if len(factors) != size:
        raise MatrixError.incompatible_shapes()
    var i = 0
    comptime for w in [width, 1]:
        while size - i >= w:
            # SAFETY: all w elements lie in the borrowed span.
            if not isfinite(
                factors.unsafe_ptr().unsafe_load[width=w](i)
            ).reduce_and():
                raise MatrixError.nonfinite_input()
            i += w


trait _ScaleFactors:
    def block[
        width: Int
    ](self, columns: SIMD[.int, width]) -> SIMD[.float64, width]:
        ...


@fieldwise_init
struct _RowScale(_ScaleFactors):
    var value: Float64

    @inline(.always)
    def block[
        width: Int
    ](self, columns: SIMD[.int, width]) -> SIMD[.float64, width]:
        return SIMD[.float64, width](self.value)


@inline(.always)
def _scale_row[
    width: Int
](
    a: CSRMatrix, i: Int, factors: Some[_ScaleFactors], mut c: CSRMatrix
) raises MatrixError:
    var k = a._offsets[i]
    var end = a._offsets[i + 1]
    comptime if width > 1:
        while end - k >= width:
            # SAFETY: these are aligned positions in the two source lists.
            # The group stays within one row and requires no SIMD alignment.
            var cols = a._columns.unsafe_ptr().unsafe_load[width=width](k)
            var v = a._values.unsafe_ptr().unsafe_load[width=width](
                k
            ) * factors.block(cols)
            if not isfinite(v).reduce_and():
                raise MatrixError.arithmetic_failure()
            var live = v.ne(0)
            if live.reduce_and():
                var p = c.nnz()
                # SAFETY: output size cannot exceed a.nnz(). Initialize
                # every new element before any further fallible operation.
                c._columns.resize(unsafe_uninit_length=p + width)
                c._values.resize(unsafe_uninit_length=p + width)
                c._columns.unsafe_ptr().unsafe_store[width=width](p, cols)
                c._values.unsafe_ptr().unsafe_store[width=width](p, v)
            elif live.reduce_or():
                var bits = _lane_mask(live)
                while bits:
                    var lane = Int(count_trailing_zeros(bits))
                    c._columns.append(cols[lane])
                    c._values.append(v[lane])
                    bits &= bits - 1
            k += width
    while k < end:
        var col = a._columns[k]
        _emit(c, col, a._values[k] * factors.block[1](col))
        k += 1


def csr_scale_rows[
    width: Int = 1
](a: CSRMatrix, factors: ImmSpan[Float64, _]) raises MatrixError -> CSRMatrix:
    """Own diag(factors) times a with finite binary64 products.

    Require one finite factor per row, including empty rows. Reject
    overflow and omit rounded zeros. Borrow without mutation. Preserve
    empty shapes. O(1+rows+nnz) work, O(width) scratch and O(1+rows+
    output nnz) result space. Width 1, 2, 4, 8 or 16.
    """
    _check_factors[width](factors, a.rows())
    var c = CSRMatrix(a.rows(), a.cols())
    for i in range(a.rows()):
        if factors[i] != 0:
            _scale_row[width](a, i, _RowScale(factors[i]), c)
        c._offsets[i + 1] = c.nnz()
    return c^


def csr_scale_rows[
    width: Int = 1
](a: CSRMatrix, factors: SparseVector) raises MatrixError -> CSRMatrix:
    """Scale by a sparse diagonal. Missing factors clear the entire row.

    Require matching length. As for dense factors, with O(1+rows+k)
    work for k entries of a in rows with nonzero factors.
    """
    _check_product_width[width]()
    if len(factors) != a.rows():
        raise MatrixError.incompatible_shapes()
    var c = CSRMatrix(a.rows(), a.cols())
    var j = 0
    for i in range(a.rows()):
        if j < factors.nnz() and factors._indices[j] == i:
            _scale_row[width](a, i, _RowScale(factors._values[j]), c)
            j += 1
        c._offsets[i + 1] = c.nnz()
    return c^
