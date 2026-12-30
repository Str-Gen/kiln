"""Borrow dynamically many homogeneous columns. See docs/zip-adapters.md."""

from ._row_view import _RowSource, _RowView
from .strided_view import ViewError
from .zip_view import ZipPolicy


@fieldwise_init
struct _ColumnRow[T: Movable, o: Origin](Copyable, Movable, Sized):
    var _columns: Span[List[Self.T], Self.o]
    var _index: Int

    def __len__(self) -> Int:
        """Return the number of columns in O(1)."""
        return len(self._columns)

    def __getitem__(
        self, j: Int
    ) raises ViewError -> ref[List[Self.T]._InteriorOrigin[Self.o]] Self.T:
        """Borrow a cell in O(1). Reject a bad column or a missing cell."""
        # Only the outer list is borrowed by the descriptor. Between
        # cell borrows the owner can change an inner list's length.
        if j < 0 or j >= len(self) or self._index >= len(self._columns[j]):
            raise ViewError.index_out_of_bounds
        return self._columns[j][self._index]


@fieldwise_init
struct _CommonRows[T: Movable, o: Origin](Copyable, Movable, _RowSource):
    comptime Row = _ColumnRow[Self.T, Self.o]
    var _columns: Span[List[Self.T], Self.o]

    def _row(self, i: Int) -> Self.Row:
        return {self._columns, i}


def zip_columns[
    T: Movable, o: Origin
](
    columns: Span[List[T], o],
    *,
    policy: ZipPolicy = ZipPolicy.shortest,
) raises ViewError -> _RowView[_CommonRows[T, o]]:
    """Borrow c lists in O(1+c) time and O(1) space. No columns gives no rows.

    Equal policy rejects length mismatch. Otherwise stop at the
    shortest initial length. Keep outer storage stationary. An
    inner resize can remove cells but never changes the chosen
    height. Access a row or one borrowed cell in O(1). Copies
    retain the same borrows.
    """
    var count = len(columns[0]) if len(columns) else 0
    for j in range(1, len(columns)):
        var n = len(columns[j])
        if policy == ZipPolicy.equal and n != count:
            raise ViewError.length_mismatch
        count = min(count, n)
    return {{columns}, count}
