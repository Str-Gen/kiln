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
