"""Borrowed Cartesian views. See docs/cartesian.md."""

from ._row_view import _RowSource, _RowView
from .strided_view import StridedView, ViewError
from .zip_adapters import _position


def cartesian_size(m: Int, n: Int) raises ViewError -> Int:
    """Multiply two nonnegative sizes in O(1), checking overflow.

    Any empty factor yields zero. Negative lengths are invalid.
    """
    if m < 0 or n < 0 or (n > 0 and m > Int.max // n):
        raise ViewError.size_overflow
    return m * n


@fieldwise_init
struct _Pair[A: Movable, B: Movable, oa: Origin, ob: Origin](Copyable, Movable):
    var _a: Pointer[Self.A, Self.oa]
    var _b: Pointer[Self.B, Self.ob]

    def first(
        self,
    ) -> ref[Self.oa] Self.A __accesses(none Self.oa, none Self.ob):
        """Lend the first source cell with its original mutability."""
        return self._a[]

    def second(
        self,
    ) -> ref[Self.ob] Self.B __accesses(none Self.oa, none Self.ob):
        """Lend the second source cell with its original mutability."""
        return self._b[]


@fieldwise_init
struct _Product[A: Movable, B: Movable, oa: Origin, ob: Origin](
    Copyable, Movable, _RowSource
):
    comptime Row = _Pair[Self.A, Self.B, Self.oa, Self.ob]
    var _a: StridedView[Self.A, Self.oa]
    var _b: StridedView[Self.B, Self.ob]

    def _row(self, i: Int) -> Self.Row:
        var n = len(self._b)
        return {_position(self._a, i // n), _position(self._b, i % n)}


def cartesian_pairs[
    A: Movable, B: Movable, oa: Origin, ob: Origin
](a: StridedView[A, oa], b: StridedView[B, ob]) raises ViewError -> _RowView[
    _Product[A, B, oa, ob]
]:
    """Borrow all pairs, last coordinate fastest. Empty factors give no rows.

    Require a representable product and stable storage. Repeated cells
    alias. Construction, copying, indexing and each step take O(1).
    """
    var n = cartesian_size(len(a), len(b))
    return {{a.copy(), b.copy()}, n}


def cartesian_pairs[
    A: Movable, B: Movable, oa: Origin, ob: Origin
](a: Span[A, oa], b: Span[B, ob]) raises ViewError -> _RowView[
    _Product[A, B, oa, ob]
]:
    """Borrow two spans with the strided overload's rules and O(1) costs."""
    return cartesian_pairs(StridedView(a, 1), StridedView(b, 1))


def _coordinate(i: Int, n: Int) raises ViewError:
    if i < 0 or i >= n:
        raise ViewError.index_out_of_bounds


def cartesian_index[
    A: Movable, B: Movable, oa: Origin, ob: Origin
](
    view: _RowView[_Product[A, B, oa, ob]], i: Int, j: Int
) raises ViewError -> Int:
    """Map two valid logical indices to a flat row in O(1).

    Empty products admit no indices. No payload reads or writes.
    """
    var n = len(view._source._b)
    _coordinate(i, len(view._source._a))
    _coordinate(j, n)
    return i * n + j


def cartesian_coordinates[
    A: Movable, B: Movable, oa: Origin, ob: Origin
](view: _RowView[_Product[A, B, oa, ob]], k: Int) raises ViewError -> Tuple[
    Int, Int
]:
    """Recover both coordinates of a valid flat index in O(1).

    Reject every index for an empty product without touching cells.
    """
    _coordinate(k, len(view))
    var n = len(view._source._b)
    return k // n, k % n
