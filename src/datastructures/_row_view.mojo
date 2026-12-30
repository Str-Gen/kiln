"""Indexed projections with exact bounds for borrowed and owned iteration."""
from std.iter import Iterable, IterableOwned, Iterator, StopIteration
from .strided_view import ViewError


trait _RowSource(Copyable, Deinitable):
    """Project a row at a known valid logical position."""

    comptime Row: Movable & Deinitable

    def _row(self, i: Int) -> Self.Row:
        ...


@fieldwise_init
struct _Borrow[R: _RowSource, o: Origin](Copyable, Movable, _RowSource):
    comptime Row = Self.R.Row
    var _owner: Pointer[Self.R, Self.o]

    def _row(self, i: Int) -> Self.Row:
        return self._owner[]._row(i)


@fieldwise_init
struct _Rows[R: _RowSource](Iterator, Movable):
    comptime Element = Self.R.Row
    var _source: Self.R
    var _i: Int
    var _stop: Int

    def bounds(self) -> Tuple[Int, Optional[Int]]:
        var remaining = self._stop - self._i
        return remaining, {remaining}

    def __next__(mut self) raises StopIteration -> Self.Element:
        if self._i == self._stop:
            raise StopIteration()
        var i = self._i
        self._i += 1
        return self._source._row(i)


@fieldwise_init
struct _RowView[R: _RowSource](
    Copyable, Iterable, IterableOwned, Movable, Sized
):
    """An indexed row view with a shared domain check and exact iterator bounds.
    """

    comptime Row = Self.R.Row
    comptime IteratorType[m: Bool, //, o: Origin[mut=m]]: Iterator = _Rows[
        _Borrow[Self.R, o]
    ]
    comptime IteratorOwnedType: Iterator = _Rows[Self.R]
    var _source: Self.R
    var _count: Int

    def __len__(self) -> Int:
        """Return the chosen domain length in O(1)."""
        return self._count

    def __getitem__(self, i: Int) raises ViewError -> Self.R.Row:
        """Check in O(1) then pay the source row cost. Reject invalid indices.
        """
        if i < 0 or i >= self._count:
            raise ViewError.index_out_of_bounds
        return self._source._row(i)

    def __iter__(ref self) -> Self.IteratorType[origin_of(self)]:
        """Borrow the view and visit logical rows from zero. Empty stops."""
        return {
            _Borrow[Self.R, origin_of(self)](Pointer(to=self._source)),
            0,
            self._count,
        }

    def __iter__(var self) -> Self.IteratorOwnedType:
        """Transfer this view's state into a fresh cursor. No source reads."""
        return self^._take_rows()

    def _take_rows(deinit self) -> Self.IteratorOwnedType:
        var n = self._count
        return {self._source^, 0, n}
