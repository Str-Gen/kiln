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


trait ColumnPadding(Copyable, Deinitable):
    """Produce an owned value for each missing cell in a padded row.

    Called once per missing cell per access, in column order. Keep
    the input unchanged during row creation. No calls on empty views.
    """

    comptime Element: Copyable & Deinitable

    def fill(self, row: Int, column: Int) -> Self.Element:
        """Return a value at nonnegative coordinates. Cost is policy-defined."""
        ...


@fieldwise_init
struct _ConstantFill[T: Copyable & Deinitable](ColumnPadding, Movable):
    comptime Element = Self.T
    var _fill: Self.T

    def fill(self, row: Int, column: Int) -> Self.Element:
        return self._fill.copy()


@fieldwise_init
struct _PaddedRows[P: ColumnPadding, o: Origin](Copyable, Movable, _RowSource):
    comptime Row = List[Self.P.Element]
    var _columns: Span[List[Self.P.Element], Self.o]
    var _policy: Self.P

    def _row(self, i: Int) -> Self.Row:
        var row = Self.Row(capacity=len(self._columns))
        for j in range(len(self._columns)):
            ref values = self._columns[j]
            if i < len(values):
                row.append(values[i].copy())
            else:
                row.append(self._policy.fill(i, j))
        return row^


def padded_columns[
    T: Copyable & Deinitable, o: Origin, P: ColumnPadding
](columns: Span[List[T], o], var policy: P,) -> _RowView[_PaddedRows[P, o]]:
    """Borrow c lists and take a padding policy. Use O(1+c) time and O(1) space.

    Keep outer storage stationary. Visit rows up to the longest
    initial length, zero for no columns. Each owned row takes
    O(1+c) time and space plus current cell copies and fill calls.
    """
    comptime assert (
        T == P.Element
    ), "padding must produce the column element type"
    var count = 0
    for col in columns:
        count = max(count, len(col))
    return {{rebind[Span[List[P.Element], o]](columns), policy^}, count}


def padded_columns[
    T: Copyable & Deinitable, o: Origin
](
    columns: Span[List[T], o],
    *,
    var fill: T,
) -> _RowView[
    _PaddedRows[_ConstantFill[T], o]
]:
    """Take a constant fill. Same bounds and lifetime as the policy overload."""
    return padded_columns(columns, _ConstantFill[T](fill^))
