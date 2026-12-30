"""Canonical sparse and structured matrices. See docs/sparse-matrix.md."""

from std.bit import log2_floor
from std.collections import ImmSpan
from std.math import isfinite, ldexp
from .bounds import lower_bound
from .dense_matrix import MatrixError
from ._exact_products import _Bins, _Factor, _add_product, _round_products


@fieldwise_init
struct SparseEntry(ImplicitlyCopyable):
    """One zero-based coordinate and weight. CSR construction validates it."""

    var row: Int
    var col: Int
    var value: Float64


def _before(a: SparseEntry, b: SparseEntry) -> Bool:
    return a.row < b.row or (a.row == b.row and a.col < b.col)


def _starts[
    row: Bool
](entries: ImmSpan[SparseEntry, _], size: Int) -> List[Int]:
    # First slot of each row or column in a stable distribution.
    var starts = List[Int](length=size + 1, fill=0)
    for item in entries:
        starts[(item.row if row else item.col) + 1] += 1
    for i in range(size):
        starts[i + 1] += starts[i]
    return starts^


def _distribute[
    row: Bool
](
    entries: ImmSpan[SparseEntry, _],
    mut starts: List[Int],
    mut output: List[SparseEntry],
):
    # Leave each start at the end of its group.
    for item in entries:
        ref slot = starts[item.row if row else item.col]
        output[slot] = item
        slot += 1


def _row_major(
    entries: ImmSpan[SparseEntry, _], rows: Int, cols: Int
) -> List[SparseEntry]:
    # Distribute entries to their rows. Order columns within each row by
    # comparison, or beforehand by another distribution if that is cheaper.
    var n = len(entries)
    var data = List[SparseEntry](length=n, fill=SparseEntry(0, 0, 0))
    var row_ends = _starts[True](entries, rows)
    var comparisons = 0
    for i in range(rows):
        var size = row_ends[i + 1] - row_ends[i]
        if size > 1:
            comparisons += size * (log2_floor(size - 1) + 1)
    if comparisons - 4 * n > cols:
        var by_column = data.copy()
        var column_ends = _starts[False](entries, cols)
        _distribute[False](entries, column_ends, by_column)
        _distribute[True](by_column, row_ends, data)
        return data^
    _distribute[True](entries, row_ends, data)
    var start = 0
    for i in range(rows):
        if row_ends[i] - start > 1:
            sort[stable=True](Span(data)[start : row_ends[i]], _before)
        start = row_ends[i]
    return data^


def _csr_shape(rows: Int, cols: Int) raises MatrixError:
    if rows < 0 or cols < 0:
        raise MatrixError.invalid_shape()
    if rows >= Int.max // 8:
        raise MatrixError.storage_bounds()


def _check_entries(
    rows: Int, cols: Int, entries: ImmSpan[SparseEntry, _]
) raises MatrixError -> Bool:
    var ordered = True
    for i in range(len(entries)):
        var item = entries[i]
        if item.row < 0 or item.row >= rows or item.col < 0 or item.col >= cols:
            raise MatrixError.index_out_of_bounds()
        if not isfinite(item.value):
            raise MatrixError.nonfinite_input()
        if ordered and i and _before(item, entries[i - 1]):
            ordered = False
    return ordered


def _sum_entries[
    T: AnyType
](group: ImmSpan[T, _], weight: Some[def(T) -> Float64]) -> Float64:
    # Each entry was validated and this group is nonempty.
    if len(group) == 1:
        return weight(group[0])
    if len(group) == 2:
        return weight(group[0]) + weight(group[1])
    var bins = _Bins(fill=0)
    var unit = _Factor(1)
    for item in group:
        _add_product(bins, unit, _Factor(weight(item)), 1)
    return _round_products(bins)


def _compact(mut data: List[SparseEntry]) raises MatrixError -> Int:
    # Write at most one element for each complete run. The next run
    # begins strictly beyond the last write, even on singleton runs.
    var start = 0
    var count = 0
    while start < len(data):
        var first = data[start]
        var stop = start + 1
        while (
            stop < len(data)
            and data[stop].row == first.row
            and data[stop].col == first.col
        ):
            stop += 1
        var value = _sum_entries(data[start:stop], lambda e: e.value)
        if not isfinite(value):
            raise MatrixError.arithmetic_failure()
        if value != 0:
            data[count] = SparseEntry(first.row, first.col, value)
            count += 1
        start = stop
    return count


def _scaled_pair[
    detect: Bool
](alpha: Float64, x: Float64, beta: Float64, y: Float64) -> Float64:
    # Each input and coefficient is finite and nonzero. A unit scaling
    # is exact, so one FMA suffices even if the other product overflows.
    if abs(alpha) == 1:
        return beta.fma(y, x if alpha == 1 else -x)
    if abs(beta) == 1:
        return alpha.fma(x, y if beta == 1 else -y)
    comptime if detect:
        # At |p| >= 2^-968 the exact product's low bit is at least
        # 2^-1074 (106 bits, allowing a carry into the next binade).
        # Below this gate an inexact residual could round to zero.
        var p = alpha * x
        if (
            isfinite(p)
            and abs(p) >= ldexp(Float64(1), -968)
            and alpha.fma(x, -p) == 0
        ):
            return beta.fma(y, p)
    var bins = _Bins(fill=0)
    _add_product(bins, _Factor(alpha), _Factor(x), 1)
    _add_product(bins, _Factor(beta), _Factor(y), 1)
    return _round_products(bins)


def _merge_supports[
    detect: Bool
](
    mut indices: List[Int],
    mut values: List[Float64],
    left_indices: ImmSpan[Int, _],
    left_values: ImmSpan[Float64, _],
    right_indices: ImmSpan[Int, _],
    right_values: ImmSpan[Float64, _],
    alpha: Float64,
    beta: Float64,
) raises MatrixError:
    # Append a canonical row, skipping supports scaled by either zero.
    var p = 0 if alpha != 0 else len(left_indices)
    var q = 0 if beta != 0 else len(right_indices)
    while p < len(left_indices) or q < len(right_indices):
        # Even the largest logical dimension excludes Int.max as an index.
        var left = left_indices[p] if p < len(left_indices) else Int.max
        var right = right_indices[q] if q < len(right_indices) else Int.max
        var value: Float64
        if left < right:
            value = alpha * left_values[p]
            p += 1
        elif right < left:
            value = beta * right_values[q]
            q += 1
        else:
            value = _scaled_pair[detect](
                alpha, left_values[p], beta, right_values[q]
            )
            p += 1
            q += 1
        if not isfinite(value):
            raise MatrixError.arithmetic_failure()
        if value != 0:
            if len(indices) == Int.max // 16:
                raise MatrixError.storage_bounds()
            indices.append(min(left, right))
            values.append(value)


struct CSRMatrix(Copyable, Movable):
    """Owned immutable compressed sparse rows with Float64 weights.

    Each row stores finite nonzeros once in increasing column order.
    Copy O(rows+nnz+1) time and storage, move O(1). Read-only spans
    borrow this matrix and must expire before it moves or is destroyed.
    """

    var _cols: Int
    var _offsets: List[Int]
    var _columns: List[Int]
    var _values: List[Float64]

    def __init__(out self, rows: Int, cols: Int) raises MatrixError:
        """Construct an all-zero matrix in O(rows+1) time and space.

        Dimensions must be nonnegative and rows+1 Int offsets must fit
        in Int bytes. Either dimension may be zero.
        """
        _csr_shape(rows, cols)
        self._cols = cols
        self._offsets = List[Int](length=rows + 1, fill=0)
        self._columns = List[Int]()
        self._values = List[Float64]()

    def __init__(
        out self, rows: Int, cols: Int, entries: ImmSpan[SparseEntry, _]
    ) raises MatrixError:
        """Copy n finite in-range entries of a valid shape, leaving inputs intact.

        Sum each coordinate exactly, round once to nearest even, reject
        overflow and omit either signed zero. Empty input gives all zeros.
        O(rows+1+n+min(cols,n log(d+1))) worst case for at most d entries
        in a row, so linear in n and the shape. No column term for
        row-major order. O(rows+1+n) scratch, plus O(cols) only within
        that bound, and O(rows+1+nnz) retained storage.
        """
        _csr_shape(rows, cols)
        var ordered = _check_entries(rows, cols, entries)
        var data: List[SparseEntry]
        if ordered:
            data = List[SparseEntry](capacity=len(entries))
            data.extend(entries)
        else:
            data = _row_major(entries, rows, cols)
        var count = _compact(data)
        self._cols = cols
        self._offsets = List[Int](length=rows + 1, fill=0)
        self._columns = List[Int](capacity=count)
        self._values = List[Float64](capacity=count)
        for k in range(count):
            var item = data[k]
            self._offsets[item.row + 1] += 1
            self._columns.append(item.col)
            self._values.append(item.value)
        for i in range(rows):
            self._offsets[i + 1] += self._offsets[i]

    def rows(self) -> Int:
        """Return the number of rows, including empty ones, in O(1)."""
        return len(self._offsets) - 1

    def cols(self) -> Int:
        """Return the number of columns in O(1)."""
        return self._cols

    def nnz(self) -> Int:
        """Return the stored nonzero count in O(1)."""
        return len(self._values)

    def row_offsets(self) -> ImmSpan[Int, origin_of(self._offsets[0])]:
        """Borrow rows+1 exclusive boundaries from 0 to nnz in O(1)."""
        return self._offsets[:]

    def column_indices(self) -> ImmSpan[Int, origin_of(self._columns[0])]:
        """Borrow nnz zero-based columns in row order in O(1)."""
        return self._columns[:]

    def values(self) -> ImmSpan[Float64, origin_of(self._values[0])]:
        """Borrow nnz values aligned with column_indices in O(1)."""
        return self._values[:]

    def __getitem__(self, row: Int, col: Int) raises MatrixError -> Float64:
        """Read a cell or +0 in O(log(2+row nnz)) time and O(1) space.

        Reject out-of-range indices, including all indices on empty axes.
        """
        if row < 0 or row >= self.rows() or col < 0 or col >= self._cols:
            raise MatrixError.index_out_of_bounds()
        var start = self._offsets[row]
        var stop = self._offsets[row + 1]
        var pos = start + lower_bound(self._columns[start:stop], col)
        if pos < stop and self._columns[pos] == col:
            return self._values[pos]
        return 0

    def transpose(self) raises MatrixError -> Self:
        """Return a new CSR matrix with rows and columns exchanged.

        O(rows+cols+nnz+1) worst-case work and O(1) auxiliary space
        besides the owned result. Preserve empty axes. Fail unchanged
        if cols+1 Int offsets exceed the byte limit.
        """
        var result = Self(self._cols, self.rows())
        if not self.nnz():
            return result^
        for col in self._columns:
            result._offsets[col + 1] += 1
        for j in range(self._cols):
            result._offsets[j + 1] += result._offsets[j]
        result._columns = List[Int](length=self.nnz(), fill=0)
        result._values = List[Float64](length=self.nnz(), fill=0)
        # Reuse row starts as write cursors. Each destination receives
        # at most one entry per source row and sees rows in order.
        for i in range(self.rows()):
            for k in range(self._offsets[i], self._offsets[i + 1]):
                var col = self._columns[k]
                var next = result._offsets[col]
                result._columns[next] = i
                result._values[next] = self._values[k]
                result._offsets[col] = next + 1
        # The cursors now hold the end of each destination row.
        for j in range(self._cols, 0, -1):
            result._offsets[j] = result._offsets[j - 1]
        result._offsets[0] = 0
        return result^

    def scaled_add(
        self, other: Self, alpha: Float64 = 1, beta: Float64 = 1
    ) raises MatrixError -> Self:
        """Return alpha*self + beta*other, rounding once per cell.

        Require equal shapes and finite scales even on empty axes. Either
        matrix may alias the other. Omit both signs of rounded zero. Reject
        overflow or more than Int.max//16 result entries. Neither input
        changes on failure. O(rows+1+nnz(self)+nnz(other)) worst-case work
        with O(rows+1+output nnz) storage, including temporary growth.
        """
        return self._merge[True](other, alpha, beta)

    def _merge[
        detect: Bool
    ](
        self, other: Self, alpha: Float64, beta: Float64
    ) raises MatrixError -> Self:
        if self.rows() != other.rows() or self._cols != other._cols:
            raise MatrixError.incompatible_shapes()
        if not isfinite(alpha) or not isfinite(beta):
            raise MatrixError.nonfinite_input()
        var result = Self(self.rows(), self._cols)
        for i in range(self.rows()):
            var p = self._offsets[i]
            var q = other._offsets[i]
            var p_end = self._offsets[i + 1]
            var q_end = other._offsets[i + 1]
            _merge_supports[detect](
                result._columns,
                result._values,
                self._columns[p:p_end],
                self._values[p:p_end],
                other._columns[q:q_end],
                other._values[q:q_end],
                alpha,
                beta,
            )
            result._offsets[i + 1] = result.nnz()
        return result^


comptime _Wide = SIMD[DType.int128, 1]


def _ramp(n: _Wide, cols: _Wide) -> _Wide:
    # Sum min(k, cols) over k=1..n, including the empty range.
    if n <= 0:
        return 0
    var m = min(n, cols)
    return ((m * (m + 1)) >> 1) + (n - m) * m


def _band_prefix(rows: Int, cols: Int, lower: Int, upper: Int) -> _Wide:
    # Sum row stops minus row starts, clipping both at cols.
    var n = _Wide(rows)
    var c = _Wide(cols)
    var u = _Wide(upper)
    return _ramp(n + u, c) - _ramp(u, c) - _ramp(n - 1 - _Wide(lower), c)


struct BandedMatrix(Copyable, Movable):
    """Own only the in-band Float64 cells, packed by increasing row and column.

    Copy O(stored_count+1), move O(1). Row spans borrow until mutation. No resizing.
    """

    var _rows: Int
    var _cols: Int
    var _lower: Int
    var _upper: Int
    var _values: List[Float64]

    def __init__(
        out self, rows: Int, cols: Int, lower: Int, upper: Int
    ) raises MatrixError:
        """Allocate zeroed cells where -upper <= row-col <= lower.

        Dimensions must be nonnegative. Require 0<=lower<=max(rows-1,0)
        and 0<=upper<=max(cols-1,0). Empty axes store no cells. Reject a
        byte count above Int.max. O(stored_count+1) time and space.
        """
        if (
            rows < 0
            or cols < 0
            or lower < 0
            or upper < 0
            or lower > max(0, rows - 1)
            or upper > max(0, cols - 1)
        ):
            raise MatrixError.invalid_shape()
        var count = _band_prefix(rows, cols, lower, upper)
        if count > _Wide(Int.max // 8):
            raise MatrixError.storage_bounds()
        self._rows = rows
        self._cols = cols
        self._lower = lower
        self._upper = upper
        self._values = List[Float64](length=Int(count), fill=0)

    def rows(self) -> Int:
        """Return the row count in O(1)."""
        return self._rows

    def cols(self) -> Int:
        """Return the column count in O(1)."""
        return self._cols

    def lower(self) -> Int:
        """Return the number of lower diagonals in O(1)."""
        return self._lower

    def upper(self) -> Int:
        """Return the number of upper diagonals in O(1)."""
        return self._upper

    def stored_count(self) -> Int:
        """Return the in-band cell count including zeros in O(1)."""
        return len(self._values)

    def _start(self, i: Int) -> Int:
        return min(self._cols, max(0, i - self._lower))

    def _stop(self, i: Int) -> Int:
        if self._upper >= self._cols - 1 - i:
            return self._cols
        return i + 1 + self._upper

    def _position(self, i: Int, j: Int) raises MatrixError -> Int:
        if i < 0 or i >= self._rows or j < 0 or j >= self._cols:
            raise MatrixError.index_out_of_bounds()
        var start = self._start(i)
        if j < start or j >= self._stop(i):
            return -1
        var offset = _band_prefix(i, self._cols, self._lower, self._upper)
        return Int(offset) + (j - start)

    def __getitem__(self, row: Int, col: Int) raises MatrixError -> Float64:
        """Read a cell or +0 beyond the band in O(1). Reject invalid indices."""
        var k = self._position(row, col)
        return self._values[k] if k >= 0 else 0

    def set(mut self, row: Int, col: Int, value: Float64) raises MatrixError:
        """Write one finite value in O(1). Fail without mutation on bad indices,
        storage_bounds for an out-of-band write (even zero), or nonfinite input.
        """
        var k = self._position(row, col)
        if k < 0:
            raise MatrixError.storage_bounds()
        if not isfinite(value):
            raise MatrixError.nonfinite_input()
        self._values[k] = value

    def _validate_vector(self, x: ImmSpan[Float64, _]) raises MatrixError:
        if len(x) != self._cols:
            raise MatrixError.incompatible_shapes()
        if self._rows > Int.max // 8:
            raise MatrixError.storage_bounds()
        if self._rows:
            for j in range(self._stop(self._rows - 1)):
                if not isfinite(x[j]):
                    raise MatrixError.nonfinite_input()

    def matvec(
        self, x: ImmSpan[Float64, _]
    ) raises MatrixError -> List[Float64]:
        """Return an owned row product for a borrowed vector of length cols.

        Require finite components in columns touching the band, including
        stored zeros. Ignore other components. Accumulate by increasing
        column with fused multiply-add, giving +0 for an empty row. Reject
        an unrepresentable result allocation and nonfinite sums. No input
        changes on failure. O(rows+stored_count+1) work, O(1) scratch.
        """
        self._validate_vector(x)
        var y = List[Float64](capacity=self._rows)
        var k = 0
        for i in range(self._rows):
            var total = Float64(0)
            for j in range(self._start(i), self._stop(i)):
                total = self._values[k].fma(x[j], total)
                k += 1
            if not isfinite(total):
                raise MatrixError.arithmetic_failure()
            y.append(total)
        return y^

    def band_row(
        self, row: Int
    ) raises MatrixError -> ImmSpan[Float64, origin_of(self._values[0])]:
        """Borrow one row's stored cells in increasing column order.

        The first column is min(cols,max(0,row-lower)). Empty rows have
        empty spans. O(1) work and space. The borrow ends before mutation.
        """
        if row < 0 or row >= self._rows:
            raise MatrixError.index_out_of_bounds()
        var start = Int(_band_prefix(row, self._cols, self._lower, self._upper))
        return self._values[
            start : start + (self._stop(row) - self._start(row))
        ]

    def _active_rows(self) -> Int:
        if not self._cols:
            return 0
        if self._cols >= self._rows - self._lower:
            return self._rows
        return self._cols + self._lower

    def transpose(self) raises MatrixError -> Self:
        """Own the transposed band in O(1+stored_count) time and space."""
        var outp = Self(self._cols, self._rows, self._upper, self._lower)
        var k = 0
        for i in range(self._active_rows()):
            for j in range(self._start(i), self._stop(i)):
                outp._values[outp._position(j, i)] = self._values[k]
                k += 1
        return outp^

    def transpose_matvec[
        width: Int = 1
    ](self, x: ImmSpan[Float64, _]) raises MatrixError -> List[Float64]:
        """Return Aᵀx without materializing Aᵀ. Use width 1, 2, 4 or 8.

        Validate the input length and components touching the band. Each
        sum is accumulated in row order with fused multiply-add. Reject
        nonfinite sums. O(cols+stored_count+1) work with O(width) scratch,
        preserving inputs and retaining no references.
        """
        comptime assert width in (1, 2, 4, 8), "invalid band product width"
        if len(x) != self._rows:
            raise MatrixError.incompatible_shapes()
        if self._cols > Int.max // 8:
            raise MatrixError.storage_bounds()
        var active = self._active_rows()
        for i in range(active):
            if not isfinite(x[i]):
                raise MatrixError.nonfinite_input()
        var outp = List[Float64](length=self._cols, fill=0)
        var k = 0
        for i in range(active):
            var j = self._start(i)
            var stop = self._stop(i)
            comptime if width > 1:
                var s = SIMD[.float64, width](x[i])
                while stop - j >= width:
                    # SAFETY: this block lies in the stored row and the
                    # corresponding destination columns. Output is fresh.
                    var a = self._values.unsafe_ptr().unsafe_load[width=width](
                        k
                    )
                    var y = outp.unsafe_ptr().unsafe_load[width=width](j)
                    outp.unsafe_ptr().unsafe_store[width=width](j, a.fma(s, y))
                    j += width
                    k += width
            while j < stop:
                outp[j] = self._values[k].fma(x[i], outp[j])
                j += 1
                k += 1
        for v in outp:
            if not isfinite(v):
                raise MatrixError.arithmetic_failure()
        return outp^
