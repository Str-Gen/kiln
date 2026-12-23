"""Sparse integer counts. See docs/blue1/sparse_histogram_2d.md."""

from std.iter import StopIteration
from .dense_histogram_2d import _check_bin
from .hash_map import HashMap, _Slot
from .integer_histogram import IntegerAxis


@fieldwise_init
struct HistogramCell(ImplicitlyCopyable):
    """Value snapshot of a logical cell, including flow coordinates."""

    var row: Int
    var column: Int
    var count: UInt64


@fieldwise_init
struct _OccupiedCells[origin: ImmOrigin](Copyable, Movable):
    var _slots: ImmSpan[_Slot[Tuple[Int, Int], UInt64], Self.origin]
    var _next: Int

    def __iter__(self) -> Self:
        return self.copy()

    def __next__(mut self) raises StopIteration -> HistogramCell:
        while self._next < len(self._slots):
            var i = self._next
            self._next += 1
            if self._slots[i].entry:
                ref cell = self._slots[i].entry.value()
                return HistogramCell(cell.key[0], cell.key[1], cell.value)
        raise StopIteration()


struct SparseHistogram2D(Copyable, Movable, Sized):
    """Store only positive cells. Never flatten the coordinate pair.

    With k live cells, O(k+1) space and copy. Hash operations are
    expected O(1), updates amortized. Worst-case search O(k+1), rebuild
    O(k²+1). Release cursors before mutation. Errors preserve contents.
    """

    var _rows: IntegerAxis
    var _columns: IntegerAxis
    var _cells: HashMap[Tuple[Int, Int], UInt64]

    def __init__(out self, rows: IntegerAxis, columns: IntegerAxis):
        """Construct empty without allocating any slots, O(1)."""
        self._rows = rows
        self._columns = columns
        self._cells = HashMap[Tuple[Int, Int], UInt64]()

    def __len__(self) -> Int:
        """Return the number of positive cells in O(1)."""
        return len(self._cells)

    def capacity(self) -> Int:
        """Return allocated hash slots in O(1)."""
        return self._cells.capacity()

    def shape(self) -> Tuple[Int, Int]:
        """Dimensions including both flow bins on each axis, O(1)."""
        return (len(self._rows) + 2, len(self._columns) + 2)

    def row_axis(self) -> IntegerAxis:
        """Copy the first axis in O(1)."""
        return self._rows

    def column_axis(self) -> IntegerAxis:
        """Copy the second axis in O(1)."""
        return self._columns

    def count(self, row: Int, column: Int) raises -> UInt64:
        """Read a logical cell, zero if absent. Reject invalid indices."""
        _check_bin(row, self._rows)
        _check_bin(column, self._columns)
        if case .some(n) = self._cells.get((row, column)):
            return n
        return 0

    def set_count(mut self, row: Int, column: Int, count: UInt64) raises:
        """Replace a logical count or erase at zero. Check both indices."""
        _check_bin(row, self._rows)
        _check_bin(column, self._columns)
        if count:
            _ = self._cells.insert((row, column), count)
        elif self._cells.remove((row, column)):
            self._cells._shrink_if_sparse()

    def fill(mut self, x: Int, y: Int, count: UInt64 = 1) raises:
        """Add a coordinate weight, rejecting overflow. Zero is a no-op."""
        if not count:
            return
        var row = self._rows.index(x)
        var column = self._columns.index(y)
        var old = self.count(row, column)
        if count > UInt64.max - old:
            raise Error("sparse cell overflow")
        _ = self._cells.insert((row, column), old + count)

    def occupied(self) -> _OccupiedCells[origin_of(self._cells._slots[0])]:
        """Borrow for one unordered pass, O(k+1) total with O(1) scratch.

        No cells when empty. Individual next calls can scan O(k+1) slots.
        """
        return _OccupiedCells[origin_of(self._cells._slots[0])](
            self._cells._slots[:], 0
        )
