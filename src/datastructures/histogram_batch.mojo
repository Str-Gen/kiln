"""Fill a fixed-rank histogram from the columns of a borrowed table."""

from std.collections import ImmSpan

from .csr_dense import DenseRows, _matrix_rows
from .dense_matrix import MatrixView
from .histogram_nd import Histogram, HistogramAccumulator, HistogramError


@inline(.always)
def _fill_block[
    P: HistogramAccumulator, rank: Int, //, w: Int, unit: Bool
](
    mut h: Histogram[rank, P],
    rows: Some[DenseRows],
    amounts: ImmSpan[P.Input, _],
    start: Int,
) raises HistogramError -> Int:
    var offsets = SIMD[.int, w](0)
    var valid = SIMD[.bool, w](fill=True)
    for d in range(rank):
        var axis = h._axes[d]
        var values = rows.row_block[w](d, start)
        var bins = axis._indices(values) + Int(axis.has_underflow())
        valid &= bins.ge(0) & bins.lt(axis.extent())
        offsets += valid.select(bins, 0) * h._cells._layout.step[d]
    var accepted = 0
    # Colliding lanes and overflow must observe the same prefix as point fills.
    for lane in range(w):
        if valid[lane]:
            comptime if unit:
                h._add(Int(offsets[lane]), P.unit())
            else:
                h._add(Int(offsets[lane]), amounts[start + lane])
            accepted += 1
    return accepted


def _fill[
    P: HistogramAccumulator, rank: Int, //, width: Int, unit: Bool
](
    mut h: Histogram[rank, P],
    rows: Some[DenseRows],
    amounts: ImmSpan[P.Input, _],
) raises HistogramError -> Int:
    comptime assert width in (1, 2, 4, 8, 16), "invalid histogram width"
    var n = rows.cols()
    if rows.rows() != rank or n < 0:
        raise HistogramError.invalid_shape
    comptime if not unit:
        if len(amounts) != n:
            raise HistogramError.length_mismatch
    var i = 0
    var accepted = 0
    comptime if width > 1:
        while i <= n - width:
            accepted += _fill_block[width, unit](h, rows, amounts, i)
            i += width
    while i < n:
        accepted += _fill_block[1, unit](h, rows, amounts, i)
        i += 1
    return accepted


def fill_histogram[
    P: HistogramAccumulator, rank: Int, //, width: Int = 1
](
    mut h: Histogram[rank, P],
    rows: Some[DenseRows],
    amounts: ImmSpan[P.Input, _],
) raises HistogramError -> Int:
    """Add a rank by n table with n amounts. Return accepted column count.

    Validate dimensions and then amount length before any updates. Ignore
    disabled flows, including their amounts. Keep the successful prefix on
    accumulation failure. Empty input returns zero. Use O(rank*(n+1)) work
    and O(width) temporary values, width 1, 2, 4, 8 or 16.
    """
    return _fill[width, False](h, rows, amounts)


def fill_histogram[
    P: HistogramAccumulator, rank: Int, //, width: Int = 1
](
    mut h: Histogram[rank, P], rows: Some[DenseRows]
) raises HistogramError -> Int:
    """Fill with unit amounts, under the same ordered batch contract."""
    return _fill[width, True](h, rows, ImmSpan[P.Input, ImmStaticOrigin]())


def fill_histogram[
    P: HistogramAccumulator, rank: Int, //, width: Int = 1
](
    mut h: Histogram[rank, P],
    rows: MatrixView[Float64, _],
    amounts: ImmSpan[P.Input, _],
) raises HistogramError -> Int __accesses(imm rows.origin):
    """Fill from a strided matrix under the DenseRows batch contract."""
    return fill_histogram[width](h, _matrix_rows(rows), amounts)


def fill_histogram[
    P: HistogramAccumulator, rank: Int, //, width: Int = 1
](
    mut h: Histogram[rank, P], rows: MatrixView[Float64, _]
) raises HistogramError -> Int __accesses(imm rows.origin):
    """Fill a strided matrix with unit amounts in logical column order."""
    return fill_histogram[width](h, _matrix_rows(rows))
