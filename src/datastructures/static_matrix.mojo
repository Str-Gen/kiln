"""Compile-time validated strided matrix layouts over fixed arrays."""

from std.collections import Array, Span
from .dense_matrix import _fits, _shared_cell
from .vector_matrix import MatrixRead


def _valid_static_layout(
    length: Int,
    rows: Int,
    cols: Int,
    row_stride: Int,
    col_stride: Int,
    offset: Int,
) -> Bool:
    if rows <= 0 or cols <= 0 or offset < 0 or offset >= length:
        return False
    var r = row_stride if rows > 1 else 0
    var c = col_stride if cols > 1 else 0
    var after = length - 1 - offset
    if not _fits(rows, r, offset, after):
        return False
    var extent = (rows - 1) * r
    if not _fits(cols, c, offset + min(0, extent), after - max(0, extent)):
        return False
    return not _shared_cell(rows, cols, r, c)


struct StaticMatrixView[
    mut: Bool,
    T: Copyable & Deinitable,
    storage_size: Int,
    origin: Origin[mut=mut],
    //,
    row_count: Int,
    col_count: Int,
    row_stride: Int = col_count,
    col_stride: Int = 1,
    offset: Int = 0,
](ImplicitlyCopyable, MatrixRead):
    """Fixed shape, fixed signed strides and offset over a borrowed Array.

    All layout parameters and backing length are checked at compile time.
    No descriptor shape/stride fields or runtime constructor error. Copies
    alias the backing array and preserve lifetime and mutability.
    """

    comptime Element = Self.T
    comptime rows = Self.row_count
    comptime cols = Self.col_count
    comptime _r = Self.row_stride if Self.rows > 1 else 0
    comptime _c = Self.col_stride if Self.cols > 1 else 0

    var _data: Span[Self.T, Self.origin]

    def __init__(
        out self, ref[Self.origin] data: Array[Self.T, Self.storage_size]
    ):
        """Borrow in O(1); reject invalid/overlapping static layout at compile time.
        """
        comptime assert _valid_static_layout(
            Self.storage_size,
            Self.rows,
            Self.cols,
            Self._r,
            Self._c,
            Self.offset,
        )
        self._data = Span(data)

    def __getitem__(
        self, row: Int, col: Int
    ) raises -> ref[Self.origin] Self.T __accesses(none Self.origin):
        """O(1) checked coordinate access, writable for mutable storage."""
        if row < 0 or row >= Self.rows or col < 0 or col >= Self.cols:
            raise Error("matrix coordinate out of bounds")
        return self._data[Self.offset + row * Self._r + col * Self._c]

    def read(self, row: Int, col: Int) raises -> Self.T:
        """Copy one coordinate, rejecting invalid indices."""
        return self[row, col].copy()
