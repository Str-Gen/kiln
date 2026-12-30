"""Sparse row products. Column-sized workspace is used only once repaid."""

from std.bit import count_trailing_zeros, log2_floor, pop_count
from std.math import iota, isfinite
from std.sys import size_of
from .dense_matrix import MatrixError
from .sparse_matrix import CSRMatrix
from .selection import _sift_down
from ._lane_mask import _lane_mask


# Merging this many heap levels, below 32 streams, costs no more than
# scattering a row and reordering it later.
comptime _Levels = 4


def _check_product_width[width: Int]():
    comptime assert width in (1, 2, 4, 8, 16), "invalid sparse product width"


@inline(.always)
def _emit(mut c: CSRMatrix, col: Int, value: Float64) raises MatrixError:
    # Rows arrive in order, one complete sum per distinct column.
    if value != 0:
        if not isfinite(value):
            raise MatrixError.arithmetic_failure()
        if len(c._values) >= Int.max // size_of[Float64]():
            raise MatrixError.storage_bounds()
        c._columns.append(col)
        c._values.append(value)


@fieldwise_init
struct _Cursor(ImplicitlyCopyable):
    var col: Int
    var left: Int
    var right: Int


def _later(a: _Cursor, b: _Cursor) -> Bool:
    # Reverse the existing max-heap primitive. Left positions break ties
    # in inner-index order, including for non-associative floating sums.
    return a.col > b.col or (a.col == b.col and a.left > b.left)


def _merged_row(
    a: CSRMatrix,
    b: CSRMatrix,
    begin: Int,
    end: Int,
    mut heap: List[_Cursor],
    mut c: CSRMatrix,
) raises MatrixError:
    for k in range(begin, end):
        var row = a._columns[k]
        var p = b._offsets[row]
        if p < b._offsets[row + 1]:
            if len(heap) >= Int.max // size_of[_Cursor]():
                raise MatrixError.storage_bounds()
            heap.append(_Cursor(b._columns[p], k, p))
    for root in range(len(heap) // 2 - 1, -1, -1):
        _sift_down(Span(heap), root, _later)
    while len(heap):
        var col = heap[0].col
        var total = Float64(0)
        while len(heap) and heap[0].col == col:
            var cur = heap[0]
            total = a._values[cur.left].fma(b._values[cur.right], total)
            cur.right += 1
            if cur.right < b._offsets[a._columns[cur.left] + 1]:
                cur.col = b._columns[cur.right]
                heap[0] = cur
            else:
                var last = heap.pop()
                if not len(heap):
                    break
                heap[0] = last
            _sift_down(Span(heap), 0, _later)
        _emit(c, col, total)


def _scattered_row(
    a: CSRMatrix,
    b: CSRMatrix,
    begin: Int,
    end: Int,
    mut sums: List[Float64],
    mut touched: List[Int],
    mut c: CSRMatrix,
) raises MatrixError:
    # Emit columns in order of first contact. A column whose sum returns to
    # zero may be listed again, but only its first listing sees the total.
    touched.clear()
    for k in range(begin, end):
        var row = a._columns[k]
        var x = a._values[k]
        for p in range(b._offsets[row], b._offsets[row + 1]):
            var col = b._columns[p]
            ref total = sums[col]
            if total == 0:
                touched.append(col)
            total = x.fma(b._values[p], total)
    for col in touched:
        _emit(c, col, sums[col])
        sums[col] = 0


def _accumulate[
    width: Int
](b: CSRMatrix, row: Int, x: Float64, first: Int, mut sums: List[Float64]):
    var p = b._offsets[row]
    var end = b._offsets[row + 1]
    comptime if width > 1:
        var xs = SIMD[.float64, width](x)
        var columns = b._columns.unsafe_ptr()
        var values = b._values.unsafe_ptr()
        var dst = sums.unsafe_ptr()
        while p <= end - width:
            # SAFETY: p through p+width-1 lie within one B row. Its
            # column indices are distinct and in [first,first+len(sums)).
            # No lane in a group depends on an earlier lane.
            var v = values.unsafe_load[width=width](p)
            var lo = b._columns[p]
            if b._columns[p + width - 1] - lo == width - 1:
                var base = lo - first
                var old = dst.unsafe_load[width=width](base)
                dst.unsafe_store[width=width](base, xs.fma(v, old))
            else:
                var idx = columns.unsafe_load[width=width](p) - first
                var old = dst.unsafe_gather[width=width](idx)
                dst.unsafe_scatter[width=width](idx, xs.fma(v, old))
            p += width
    while p < end:
        var j = b._columns[p] - first
        sums[j] = x.fma(b._values[p], sums[j])
        p += 1


def _flush[
    width: Int
](
    mut sums: List[Float64], first: Int, size: Int, mut c: CSRMatrix
) raises MatrixError:
    var j = 0
    var nnz = 0
    var buf = sums.unsafe_ptr()
    while j <= size - width:
        # SAFETY: size is the active prefix of sums.
        var block = buf.unsafe_load[width=width](j)
        if not isfinite(block).reduce_and():
            raise MatrixError.arithmetic_failure()
        nnz += Int(pop_count(_lane_mask(block.ne(0))))
        j += width
    while j < size:
        if not isfinite(sums[j]):
            raise MatrixError.arithmetic_failure()
        nnz += Int(sums[j] != 0)
        j += 1

    var pos = c.nnz()
    if nnz > Int.max // size_of[Float64]() - pos:
        raise MatrixError.storage_bounds()
    # SAFETY: the first pass validated every live sum and counted nnz
    # nonzero values. The second initializes exactly those nnz fresh
    # slots without reading them first. No throwing operations remain.
    c._columns.resize(unsafe_uninit_length=pos + nnz)
    c._values.resize(unsafe_uninit_length=pos + nnz)
    var dst = c._values.unsafe_ptr()
    var cols = c._columns.unsafe_ptr()
    j = 0
    while j <= size - width:
        # SAFETY: valid input group and enough space for its live
        # columns. Restore the workspace for the next row.
        var v = buf.unsafe_load[width=width](j)
        buf.unsafe_store[width=width](j, SIMD[.float64, width](0))
        var live = v.ne(0)
        if live.reduce_and():
            cols.unsafe_store[width=width](pos, iota[.int, width](first + j))
            dst.unsafe_store[width=width](pos, v)
            pos += width
        elif live.reduce_or():
            var mask = _lane_mask(live)
            while mask:
                var lane = Int(count_trailing_zeros(mask))
                cols.unsafe_store(pos, first + j + lane)
                dst.unsafe_store(pos, v[lane])
                pos += 1
                mask &= mask - 1
        j += width
    while j < size:
        if sums[j] != 0:
            # SAFETY: each nonzero tail element has a fresh output slot.
            cols.unsafe_store(pos, first + j)
            dst.unsafe_store(pos, sums[j])
            pos += 1
        sums[j] = 0
        j += 1


def csr_matmul[
    width: Int = 1
](a: CSRMatrix, b: CSRMatrix) raises MatrixError -> CSRMatrix:
    """Return a canonical CSR product. Require a.cols()==b.rows().

    Leave both operands unchanged, including aliases. Empty and all-zero
    operands give a zero matrix of the requested shape. Accumulate in
    increasing inner-index order by binary64 FMA from +0. Omit signed
    zeros and reject nonfinite results or unrepresentable storage.
    Width is 1, 2, 4, 8 or 16 across distinct columns in a single row.

    Let P be the number of generated products and h the maximum number
    of participating right rows per output row. Worst-case total work
    O(1+a.rows()+a.nnz()+P+min(b.cols(), P log(h+2))). O(h+s) scratch
    where s is the largest compact range used, at most four times the
    largest generated row. Once merging has cost more than b.cols(), use
    O(b.cols()+P) scratch instead. See docs/sparse-products.md.
    """
    _check_product_width[width]()
    if a.cols() != b.rows():
        raise MatrixError.incompatible_shapes()
    var c = CSRMatrix(a.rows(), b.cols())
    if not a.nnz() or not b.nnz():
        return c^
    var sums = List[Float64]()
    var heap = List[_Cursor]()
    var touched = List[Int]()
    var comparisons = 0
    var scatter = False
    for row in range(a.rows()):
        var begin = a._offsets[row]
        var end = a._offsets[row + 1]
        var first = b.cols()
        var stop = 0
        var products = 0
        var streams = 0
        for k in range(begin, end):
            var r = a._columns[k]
            var lo = b._offsets[r]
            var hi = b._offsets[r + 1]
            if lo != hi:
                # A row picks each B row at most once. Thus products
                # is bounded by b.nnz(), even for enormous column counts.
                products += hi - lo
                streams += 1
                first = min(first, b._columns[lo])
                stop = max(stop, b._columns[hi - 1] + 1)
        if products:
            var size = stop - first
            if size <= 4 * products and size <= Int.max // size_of[Float64]():
                if len(sums) < size:
                    sums.resize(size, 0)
                for k in range(begin, end):
                    _accumulate[width](
                        b, a._columns[k], a._values[k], first, sums
                    )
                _flush[width](sums, first, size, c)
            else:
                if not scatter:
                    # Merge until the levels beyond the first few would
                    # have paid for a table over all columns.
                    var levels = max(0, log2_floor(streams) - _Levels)
                    comparisons += products * levels
                    if comparisons > b.cols():
                        scatter = True
                        sums.resize(b.cols(), 0)
                if scatter:
                    _scattered_row(a, b, begin, end, sums, touched, c)
                else:
                    _merged_row(a, b, begin, end, heap, c)
        c._offsets[row + 1] = c.nnz()
    if scatter:
        # Each stable distribution by column orders the rows it creates.
        return c.transpose().transpose()
    return c^
