"""Checked borrowed matrices. See docs/dense-matrix.md."""

from std.bit import count_trailing_zeros
from std.math import gcd


union MatrixError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid matrix shape, storage layout or logical index."""

    case invalid_shape()
    case storage_bounds()
    case overlapping_elements()
    case index_out_of_bounds()


def _fits(count: Int, step: Int, before: Int, after: Int) -> Bool:
    # Each allowance is nonnegative. Avoid abs(Int.min) and avoid
    # multiplying until both endpoint offsets are known to fit.
    if count <= 1:
        return True
    if step < 0:
        return step >= -(before // (count - 1))
    return step <= after // (count - 1)


def _shared_cell(n: Int, m: Int, r: Int, c: Int) -> Bool:
    # The smallest nonzero collision has row and column separations
    # |c|/gcd and |r|/gcd. Only strides active in the view matter.
    if (n > 1 and r == 0) or (m > 1 and c == 0):
        return True
    if n == 1 or m == 1:
        return False
    var u = abs(r)
    var v = abs(c)
    if u > v * (m - 1) or v > u * (n - 1):
        return False
    # Enter the pinned binary GCD with the first operand odd after
    # its common power of two is removed.
    if count_trailing_zeros(u) > count_trailing_zeros(v):
        u, v = v, u
    var divisor = gcd(u, v)
    return abs(c) // divisor < n and abs(r) // divisor < m


def _slice_axis(
    start: Int, count: Int, step: Int, length: Int
) raises MatrixError:
    if start < 0 or start > length:
        raise MatrixError.index_out_of_bounds()
    if count == 0:
        return
    if start == length or not _fits(count, step, start, length - 1 - start):
        raise MatrixError.index_out_of_bounds()
    if count > 1 and step == 0:
        raise MatrixError.overlapping_elements()


struct MatrixView[mut: Bool, //, T: AnyType, origin: Origin[mut=mut]](
    ImplicitlyCopyable
):
    """Borrow distinct cells in a Span with signed row and column strides.

    A copy, transpose or slice aliases the same backing elements and
    preserves the span's mutability and lifetime. Keep storage alive and
    stable. Do not resize it while borrowed. Separate views may overlap.
    Writes through mutable references are visible in every alias.
    Descriptors need O(1) space and copy no elements.
    """

    var _data: Span[Self.T, Self.origin]
    var _rows: Int
    var _cols: Int
    var _offset: Int
    var _r: Int
    var _c: Int

    def __init__(
        out self,
        data: Span[Self.T, Self.origin],
        rows: Int,
        cols: Int,
        *,
        offset: Int = 0,
        row_stride: Optional[Int] = None,
        col_stride: Int = 1,
    ) raises MatrixError:
        """Map (i,j) to offset+i*row_stride+j*col_stride, in elements.

        Row stride defaults to cols. Reject negative sizes, out-of-span
        cells and internal aliases. Empty views accept 0<=offset<=len(data).
        Normalize unused strides to zero. No reads or writes. O(1) with
        fixed-width Int, at most O(log(len(data)+2)) word operations.
        """
        if rows < 0 or cols < 0:
            raise MatrixError.invalid_shape()
        if offset < 0 or offset > len(data):
            raise MatrixError.storage_bounds()
        var r = row_stride.or_else(cols) if rows > 1 and cols > 0 else 0
        var c = col_stride if cols > 1 and rows > 0 else 0
        if rows and cols:
            var after = len(data) - offset
            if after == 0 or not _fits(rows, r, offset, after - 1):
                raise MatrixError.storage_bounds()
            var extent = (rows - 1) * r
            if not _fits(
                cols, c, offset + min(0, extent), after - 1 - max(0, extent)
            ):
                raise MatrixError.storage_bounds()
            if _shared_cell(rows, cols, r, c):
                raise MatrixError.overlapping_elements()
        self._data = data
        self._rows = rows
        self._cols = cols
        self._offset = offset
        self._r = r
        self._c = c

    def rows(self) -> Int:
        """Return the logical row count in O(1), including for empty views."""
        return self._rows

    def cols(self) -> Int:
        """Return the logical column count in O(1), even for zero rows."""
        return self._cols

    def row_stride(self) -> Int:
        """Return the signed row step in elements, zero when unused. O(1)."""
        return self._r

    def col_stride(self) -> Int:
        """Return the signed column step, zero when unused. O(1)."""
        return self._c

    def _index(self, i: Int, j: Int) -> Int:
        return self._offset + i * self._r + j * self._c

    def __getitem__(
        self, row: Int, col: Int
    ) raises MatrixError -> ref[Self.origin] Self.T:
        """Borrow one cell in O(1), writable for mutable spans.

        Require 0<=row<rows and 0<=col<cols. Empty views reject all
        indices. A returned reference borrows the backing storage.
        """
        if row < 0 or row >= self._rows or col < 0 or col >= self._cols:
            raise MatrixError.index_out_of_bounds()
        return self._data[self._index(row, col)]

    def transpose(self) -> Self:
        """Return an O(1) alias with axes exchanged, including empty axes."""
        var view = self
        view._rows = self._cols
        view._cols = self._rows
        view._r = self._c
        view._c = self._r
        return view

    def slice(
        self,
        row: Int,
        col: Int,
        rows: Int,
        cols: Int,
        *,
        row_step: Int = 1,
        col_step: Int = 1,
    ) raises MatrixError -> Self:
        """Return a checked O(1) alias starting at (row,col).

        Use nonnegative counts and signed steps in logical indices.
        Each nonempty axis must stay inside its parent without repeats.
        An empty axis allows a start through its one-past-end position.
        Do not read, write or copy cells, including on failure.
        """
        if rows < 0 or cols < 0:
            raise MatrixError.invalid_shape()
        _slice_axis(row, rows, row_step, self._rows)
        _slice_axis(col, cols, col_step, self._cols)
        var view = self
        if rows and cols:
            view._offset = self._index(row, col)
        view._rows = rows
        view._cols = cols
        # The difference of two valid physical indices is representable.
        # Avoid even forming that difference for an unused axis.
        view._r = self._r * row_step if rows > 1 and cols > 0 else 0
        view._c = self._c * col_step if cols > 1 and rows > 0 else 0
        return view
