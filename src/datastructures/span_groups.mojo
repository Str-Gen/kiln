"""Borrow groups from contiguous spans. See docs/span-groups.md."""
from std.collections import ImmSpan, Span
from ._row_view import _RowSource, _RowView
from .strided_view import StridedView, ViewError


@fieldwise_init
struct _Windows[T: AnyType, o: Origin, partial: Bool = False](
    Copyable, Movable, _RowSource
):
    comptime Row = Span[Self.T, Self.o]
    var _data: Self.Row
    var _width: Int
    var _step: Int

    def _row(self, i: Int) -> Self.Row:
        var first = i * self._step
        var size = self._width
        comptime if Self.partial:
            size = min(size, len(self._data) - first)
        return self._data[first : first + size]


def sliding_windows[
    T: AnyType, o: ImmOrigin
](
    data: ImmSpan[T, o], width: Int, *, step: Int = 1
) raises ViewError -> _RowView[_Windows[T, o]]:
    """Borrow full read-only windows starting at multiples of step.

    Require positive width and step. No windows for an empty or shorter
    input. Keep the source stationary through the last derived borrow.
    O(1) time and space to construct, index or advance by one window.
    """
    if width <= 0:
        raise ViewError.invalid_width
    if step <= 0:
        raise ViewError.invalid_step
    # The last valid start is at most len(data)-width. Compute the
    # number of starts first, so even Int.max steps cannot overflow.
    var n = len(data)
    var count = 0 if n < width else 1 + (n - width) // step
    return {{data, width, step}, count}


def chunks[
    T: AnyType, o: Origin, //, drop_remainder: Bool = False
](data: Span[T, o], width: Int) raises ViewError -> _RowView[
    _Windows[T, o, not drop_remainder]
]:
    """Borrow disjoint spans retaining mutability. Require positive width.

    Empty yields nothing. Keep a short last span unless drop_remainder.
    Construction, indexing and individual steps take O(1) time and space.
    Keep the source stationary through every derived span and reference.
    """
    if width <= 0:
        raise ViewError.invalid_width
    var count = len(data) // width
    comptime if not drop_remainder:
        count += Int(len(data) % width != 0)
    return {{data, width, width}, count}


@fieldwise_init
struct _AdjacentPair[T: AnyType, o: Origin](Copyable, Movable):
    """A single borrow and two positions in it. Copies alias the same cells."""

    var _data: Span[Self.T, Self.o]
    var _first: Int
    var _second: Int

    def first(self) -> ref[Self.o] Self.T __accesses(none Self.o):
        """Lend the earlier logical cell with source mutability in O(1)."""
        return self._data[self._first]

    def second(self) -> ref[Self.o] Self.T __accesses(none Self.o):
        """Lend the next logical cell with source mutability in O(1)."""
        return self._data[self._second]


@fieldwise_init
struct _Neighbors[T: AnyType, o: Origin](Copyable, Movable, _RowSource):
    comptime Row = _AdjacentPair[Self.T, Self.o]
    var _data: Span[Self.T, Self.o]
    var _start: Int
    var _step: Int

    def _row(self, i: Int) -> Self.Row:
        var a = self._start + i * self._step
        return {self._data, a, a + self._step}


def adjacent_pairs[
    T: AnyType, o: Origin
](data: Span[T, o]) -> _RowView[_Neighbors[T, o]]:
    """Borrow consecutive positions, retaining mutability and overlap.

    Fewer than two elements yield no rows. O(1) time and space to
    construct, index or step. Keep storage live and stationary.
    """
    return {{data, 0, 1}, max(0, len(data) - 1)}


def adjacent_pairs[
    T: Movable, o: Origin
](data: StridedView[T, o]) -> _RowView[_Neighbors[T, o]]:
    """Borrow adjacent positions in logical order, including reversed views.

    Bounds, costs and lifetime requirements match the contiguous overload.
    """
    return {{data._data, data._start, data._step}, max(0, len(data) - 1)}
