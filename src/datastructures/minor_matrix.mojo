"""Writable fixed-shape row and column deletion views over checked matrices."""

from .dense_matrix import MatrixView, MatrixError
from .vector_matrix import MatrixRead


struct MinorMatrixView[
    mut: Bool,
    T: Copyable & Deinitable,
    origin: Origin[mut=mut],
    //,
    source_rows: Int,
    source_cols: Int,
    drop_row: Int = -1,
    drop_col: Int = -1,
](ImplicitlyCopyable, MatrixRead):
    """Alias all but a selected row and/or column of a checked matrix.

    Use -1 to keep an axis. At least one axis must lose a coordinate and the
    result must remain nonempty. Dimensions and deleted indices are compile-
    time facts. The underlying MatrixView retains storage origin and bounds.
    """

    comptime Element = Self.T
    comptime rows = Self.source_rows - Int(Self.drop_row >= 0)
    comptime cols = Self.source_cols - Int(Self.drop_col >= 0)
    var _source: MatrixView[Self.T, Self.origin]

    def __init__(
        out self, source: MatrixView[Self.T, Self.origin]
    ) raises MatrixError:
        """Check source shape, borrow descriptor in O(1), no element access."""
        comptime assert -1 <= Self.drop_row < Self.source_rows
        comptime assert -1 <= Self.drop_col < Self.source_cols
        comptime assert Self.drop_row >= 0 or Self.drop_col >= 0
        comptime assert Self.rows > 0 and Self.cols > 0
        if (
            source.rows() != Self.source_rows
            or source.cols() != Self.source_cols
        ):
            raise MatrixError.incompatible_shapes()
        self._source = source

    def __getitem__(
        self, row: Int, col: Int
    ) raises MatrixError -> ref[Self.origin] Self.T:
        """Borrow one result coordinate in O(1), writable for mutable source."""
        if row < 0 or row >= Self.rows or col < 0 or col >= Self.cols:
            raise MatrixError.index_out_of_bounds()
        var r = row + Int(Self.drop_row >= 0 and row >= Self.drop_row)
        var c = col + Int(Self.drop_col >= 0 and col >= Self.drop_col)
        return self._source[r, c]

    def read(self, row: Int, col: Int) raises -> Self.T:
        """Copy a result coordinate or reject an invalid index."""
        return self[row, col].copy()
