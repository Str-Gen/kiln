"""Lazy traversal of ragged lists and span groups. See docs/span-groups.md."""
from std.builtin.rebind import downcast
from std.iter import Iterable, Iterator, StopIteration
from ._row_view import _RowView
from .span_groups import _Windows
from .strided_view import ViewError


trait _GroupSource(Copyable, Deinitable):
    comptime Row: TrivialRegisterPassable & Sized

    def _count(self) -> Int:
        ...

    def _span(self, i: Int) -> Self.Row:
        ...


@fieldwise_init
struct _Lists[T: Movable, o: Origin](Copyable, Movable, _GroupSource):
    comptime Row = Span[Self.T, List[Self.T]._InteriorOrigin[Self.o]]
    var _rows: Span[List[Self.T], Self.o]

    def _count(self) -> Int:
        return len(self._rows)

    def _span(self, i: Int) -> Self.Row:
        return self._rows[i][:]


@fieldwise_init
struct _Groups[T: Movable, o: Origin, partial: Bool](
    Copyable, Movable, _GroupSource
):
    comptime Row = Span[Self.T, Self.o]
    var _rows: _RowView[_Windows[Self.T, Self.o, Self.partial]]

    def _count(self) -> Int:
        return len(self._rows)

    def _span(self, i: Int) -> Self.Row:
        return self._rows._source._row(i)


# Track the outer origin exactly once. List cells belong to its interior,
# while the cells of projected span groups already have the data origin.
@fieldwise_init
struct _FlatCursor[T: Movable, outer: Origin, nested: Bool, R: _GroupSource](
    Copyable, Movable
):
    comptime Element = Self.T
    var _source: Self.R
    var _outer: Int
    var _inner: Int

    def bounds(self) -> Tuple[Int, Optional[Int]]:
        if self._outer == self._source._count():
            return 0, {0}
        return 0, None

    @inline(.always)
    def _step(mut self) raises StopIteration -> Self.R.Row:
        # Return the checked row so both origin specializations can use
        # it without recomputing the span or caching a borrow.
        while self._outer < self._source._count():
            var row = self._source._span(self._outer)
            if self._inner < len(row):
                self._inner += 1
                return row
            self._outer += 1
            self._inner = 0
        raise StopIteration()

    @inline(.always)
    def __next__(
        mut self,
    ) raises StopIteration -> ref[
        List[Self.T]._InteriorOrigin[Self.outer]
    ] Self.T where Self.nested:
        var row = self._step()
        return rebind[Span[Self.T, List[Self.T]._InteriorOrigin[Self.outer]]](
            row
        )[self._inner - 1]

    @inline(.always)
    def __next__(
        mut self,
    ) raises StopIteration -> ref[Self.outer] Self.T where not Self.nested:
        var row = self._step()
        return rebind[Span[Self.T, Self.outer]](row)[self._inner - 1]


# Iterator needs an unconditional __next__ for each Copyable type. Give
# the two storage families precise result origins. Joining parent and
# interior origins here would make writes through the result ambiguous.
@fieldwise_init
struct _ReadLists[T: Copyable, o: Origin, R: _GroupSource](
    Copyable, Iterator, Movable
):
    comptime Element = Self.T
    var cursor: _FlatCursor[Self.T, Self.o, True, Self.R]

    def bounds(self) -> Tuple[Int, Optional[Int]]:
        return self.cursor.bounds()

    @inline(.always)
    def __next__(
        mut self,
    ) raises StopIteration -> ref[List[Self.T]._InteriorOrigin[Self.o]] Self.T:
        return self.cursor.__next__()


@fieldwise_init
struct _ReadGroups[T: Copyable, o: Origin, R: _GroupSource](
    Copyable, Iterator, Movable
):
    comptime Element = Self.T
    var cursor: _FlatCursor[Self.T, Self.o, False, Self.R]

    def bounds(self) -> Tuple[Int, Optional[Int]]:
        return self.cursor.bounds()

    @inline(.always)
    def __next__(mut self) raises StopIteration -> ref[Self.o] Self.T:
        return self.cursor.__next__()


@fieldwise_init
struct _Flat[T: Movable, outer: Origin, nested: Bool, R: _GroupSource](
    Copyable, Iterable where conforms_to(T, Copyable), Movable
):
    comptime IteratorType[m: Bool, //, o: Origin[mut=m]]: Iterator = _ReadLists[
        downcast[Self.T, Copyable], Self.outer, Self.R
    ] if Self.nested else _ReadGroups[
        downcast[Self.T, Copyable], Self.outer, Self.R
    ]
    var _source: Self.R

    def count(self) raises ViewError -> Int:
        """Sum r row lengths in O(1+r) time and O(1) space. Reject overflow."""
        var n = 0
        for i in range(self._source._count()):
            var size = len(self._source._span(i))
            if size > Int.max - n:
                raise ViewError.size_overflow
            n += size
        return n

    def _seek(self, var i: Int) raises ViewError -> Tuple[Int, Int]:
        if i >= 0:
            for j in range(self._source._count()):
                var row = self._source._span(j)
                if i < len(row):
                    return j, i
                i -= len(row)
        raise ViewError.index_out_of_bounds

    def __getitem__(
        self, i: Int
    ) raises ViewError -> ref[
        List[Self.T]._InteriorOrigin[Self.outer]
    ] Self.T where Self.nested:
        """Borrow one list cell in O(1+r) time and O(1) space. Reject invalid indices.
        """
        var (row, col) = self._seek(i)
        return rebind[Span[Self.T, List[Self.T]._InteriorOrigin[Self.outer]]](
            self._source._span(row)
        )[col]

    def __getitem__(
        self, i: Int
    ) raises ViewError -> ref[Self.outer] Self.T where not Self.nested:
        """Borrow one span cell with the same bounds and costs as list indexing.
        """
        var (row, col) = self._seek(i)
        return rebind[Span[Self.T, Self.outer]](self._source._span(row))[col]

    def __iter__(
        ref self,
    ) -> Self.IteratorType[origin_of(self)] where conforms_to(Self.T, Copyable):
        """Start a borrowing iterator in O(1). Materializing values may copy."""
        comptime if Self.nested:
            return rebind[Self.IteratorType[origin_of(self)]](
                _ReadLists[Self.T, Self.outer, Self.R](
                    {self._source.copy(), 0, 0}
                )
            ).copy()
        else:
            return rebind[Self.IteratorType[origin_of(self)]](
                _ReadGroups[Self.T, Self.outer, Self.R](
                    {self._source.copy(), 0, 0}
                )
            ).copy()

    def __iter__(
        ref self,
    ) -> _FlatCursor[
        Self.T, Self.outer, Self.nested, Self.R
    ] where not conforms_to(Self.T, Copyable):
        """Borrow even move-only cells in direct loops. Start in O(1)."""
        return {self._source.copy(), 0, 0}


def flatten[
    T: Movable, o: Origin
](rows: Span[List[T], o]) -> _Flat[T, o, True, _Lists[T, o]]:
    """Borrow ragged rows in O(1). Skip empty rows and retain cell mutability.

    Visit r rows of n cells in O(1+r+n) time and O(1) space. Keep both
    levels of storage stationary through the last cell reference.
    """
    return {{rows}}


def flatten[
    T: Movable, o: Origin, partial: Bool
](rows: _RowView[_Windows[T, o, partial]]) -> _Flat[
    T, o, False, _Groups[T, o, partial]
]:
    """Borrow windows or chunks in O(1). Empty input produces no cells.

    Same costs and lifetimes as for lists. Repeat every overlap.
    """
    return {{rows.copy()}}
