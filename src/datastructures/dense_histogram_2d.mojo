"""Checked row-major counts. See docs/blue1/dense_histogram_2d.md."""

from std.sys import size_of
from .integer_histogram import IntegerAxis
from .histogram import _add_count


def _check_bin(i: Int, axis: IntegerAxis) raises:
    if i < -1 or i > len(axis):
        raise Error("bin index outside axis and flows")


struct DenseHistogram2D(Copyable, Movable):
    """Own R+2 by C+2 cells. Both axes have two separate flow bins.

    Creation and independent copies take O((R+2)(C+2)) time and space.
    Reads return values. Only counts() allocates a snapshot.
    """

    var _rows: IntegerAxis
    var _columns: IntegerAxis
    var _counts: List[UInt64]

    def __init__(out self, rows: IntegerAxis, columns: IntegerAxis) raises:
        """Check layout before allocation and create zero counts."""
        var height = len(rows) + 2
        var width = len(columns) + 2
        if height > (Int.max // size_of[UInt64]()) // width:
            raise Error("dense histogram size exceeds addressable storage")
        self._rows = rows
        self._columns = columns
        self._counts = List[UInt64](length=height * width, fill=0)

    def row_axis(self) -> IntegerAxis:
        """First-coordinate axis, O(1)."""
        return self._rows

    def column_axis(self) -> IntegerAxis:
        """Second-coordinate axis, O(1)."""
        return self._columns

    def shape(self) -> Tuple[Int, Int]:
        """Physical row and column counts including flows, O(1)."""
        return (len(self._rows) + 2, len(self._columns) + 2)

    def slot(self, row: Int, column: Int) raises -> Int:
        """O(1) row-major offset. Require -1..R and -1..C inclusive."""
        _check_bin(row, self._rows)
        _check_bin(column, self._columns)
        return (row + 1) * (len(self._columns) + 2) + (column + 1)

    def bin_indices(self, slot: Int) raises -> Tuple[Int, Int]:
        """O(1) inverse of slot. Raise for offsets outside the storage."""
        if slot < 0 or slot >= len(self._counts):
            raise Error("dense histogram offset out of bounds")
        var stride = len(self._columns) + 2
        return (slot // stride - 1, slot % stride - 1)

    def count(self, row: Int, column: Int) raises -> UInt64:
        """Read a logical cell, including flows, with slot() checks in O(1)."""
        return self._counts[self.slot(row, column)]

    def set_count(mut self, row: Int, column: Int, count: UInt64) raises:
        """Replace one logical cell in O(1). Invalid indices raise unchanged."""
        var i = self.slot(row, column)
        self._counts[i] = count

    def fill(mut self, x: Int, y: Int, count: UInt64 = 1) raises:
        """Increment by coordinates in O(1), rejecting overflow unchanged."""
        var i = self.slot(self._rows.index(x), self._columns.index(y))
        _add_count(self._counts, i, count)

    def counts(self) -> List[UInt64]:
        """Own all cells in row-major order. O((R+2)(C+2)) time and space."""
        return self._counts.copy()
