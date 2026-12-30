"""Diagonals and structure-preserving operations on compressed rows."""

from std.bit import count_trailing_zeros
from std.collections import ImmSpan
from std.math import isfinite
from ._lane_mask import _lane_mask
from .bounds import _gallop_index, _ascending, lower_bound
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
        var start = a._offsets[row + i]
        var end = a._offsets[row + i + 1]
        if start == end:
            continue
        var j = col + i
        var first = a._columns[start]
        var last = a._columns[end - 1]
        if j < first or j > last:
            continue
        var pos = start
        if last - first == end - start - 1:
            # Consecutive columns give the answer directly.
            pos += j - first
        elif first != j:
            # Try the first stride as a hint for regularly sampled rows.
            # Only trust the candidate after checking its actual index.
            var step = a._columns[start + 1] - first
            var candidate = (j - first) // step
            if candidate < end - start and a._columns[start + candidate] == j:
                pos += candidate
            else:
                pos += lower_bound(a.column_indices()[start:end], j)
                if a._columns[pos] != j:
                    continue
        result._indices.append(i)
        result._values.append(a._values[pos])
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
def _append_block[
    width: Int
](
    mut c: CSRMatrix, cols: SIMD[.int, width], v: SIMD[.float64, width]
) raises MatrixError:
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
            _append_block(c, cols, v)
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


@fieldwise_init
struct _ColumnScale[o: ImmOrigin](_ScaleFactors):
    var values: ImmSpan[Float64, Self.o]

    @inline(.always)
    def block[
        width: Int
    ](self, columns: SIMD[.int, width]) -> SIMD[.float64, width]:
        comptime if width == 1:
            return self.values[columns]
        else:
            # SAFETY: factors cover the column domain. Increasing columns
            # with endpoint difference width-1 are exactly consecutive.
            var p = self.values.unsafe_ptr()
            if columns[width - 1] - columns[0] == width - 1:
                return p.unsafe_load[width=width](columns[0])
            return p.unsafe_gather[width=width](columns)


def csr_scale_columns[
    width: Int = 1
](a: CSRMatrix, factors: ImmSpan[Float64, _]) raises MatrixError -> CSRMatrix:
    """Own a times diag(factors) for one finite factor per column.

    Check length, all factors and product finiteness in order. Drop
    rounded zeros. Preserve inputs and empty shapes. O(1+rows+cols+nnz)
    work, O(width) scratch and O(1+rows+output nnz) result storage.
    Width 1, 2, 4, 8 or 16.
    """
    _check_factors[width](factors, a.cols())
    var c = CSRMatrix(a.rows(), a.cols())
    var weights = _ColumnScale(factors)
    for i in range(a.rows()):
        _scale_row[width](a, i, weights, c)
        c._offsets[i + 1] = c.nnz()
    return c^


def _intersect_row[
    width: Int
](a: CSRMatrix, i: Int, f: SparseVector, mut c: CSRMatrix) raises MatrixError:
    var start = a._offsets[i]
    var cols = a.column_indices()[start : a._offsets[i + 1]]
    var indices = f.indices()
    var j = 0
    var k = 0
    while j < len(cols) and k < len(indices):
        if cols[j] < indices[k]:
            j = _gallop_index(cols, indices[k], _ascending[Int], j)
        elif indices[k] < cols[j]:
            k = _gallop_index(indices, cols[j], _ascending[Int], k)
        else:
            comptime if width > 1:
                if len(cols) - j >= width and len(indices) - k >= width:
                    # SAFETY: both full groups are live. Each value array
                    # has exactly as many elements as its paired indices.
                    var left = cols.unsafe_ptr().unsafe_load[width=width](j)
                    var right = indices.unsafe_ptr().unsafe_load[width=width](k)
                    if left.eq(right).reduce_and():
                        var x = a._values.unsafe_ptr().unsafe_load[width=width](
                            start + j
                        )
                        var y = f._values.unsafe_ptr().unsafe_load[width=width](
                            k
                        )
                        _append_block(c, left, x * y)
                        j += width
                        k += width
                        continue
            _emit(c, cols[j], a._values[start + j] * f._values[k])
            j += 1
            k += 1


def csr_scale_columns[
    width: Int = 1
](a: CSRMatrix, factors: SparseVector) raises MatrixError -> CSRMatrix:
    """Scale by a sparse diagonal. Missing factors clear that column.

    Require matching length. As for dense factors, with O(1+rows+nnz*
    log(2+factors.nnz())) worst-case work and no column-sized storage.
    """
    _check_product_width[width]()
    if len(factors) != a.cols():
        raise MatrixError.incompatible_shapes()
    var c = CSRMatrix(a.rows(), a.cols())
    if not factors.nnz():
        return c^
    for i in range(a.rows()):
        _intersect_row[width](a, i, factors, c)
        c._offsets[i + 1] = c.nnz()
    return c^
