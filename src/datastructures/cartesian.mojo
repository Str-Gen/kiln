"""Borrowed Cartesian views. See docs/cartesian.md."""

from std.collections import MutSpan
from .project_rows import LaneTripleTransform, _page
from .zip_view import LanePairTransform
from ._row_view import _RowSource, _RowView
from .strided_view import StridedView, ViewError, _LaneInput, _lane_input
from .zip_adapters import _position, _Triple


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


def cartesian_size(m: Int, n: Int, p: Int) raises ViewError -> Int:
    """Check all lengths and their product in O(1), including zero axes."""
    if m < 0 or n < 0 or p < 0:
        raise ViewError.size_overflow
    if not m or not n or not p:
        return 0
    return cartesian_size(cartesian_size(m, n), p)


@fieldwise_init
struct _Product3[
    A: Movable, B: Movable, C: Movable, oa: Origin, ob: Origin, oc: Origin
](Copyable, Movable, _RowSource):
    comptime Row = _Triple[Self.A, Self.B, Self.C, Self.oa, Self.ob, Self.oc]
    var _a: StridedView[Self.A, Self.oa]
    var _b: StridedView[Self.B, Self.ob]
    var _c: StridedView[Self.C, Self.oc]

    def _coordinates(self, index: Int) -> Tuple[Int, Int, Int]:
        var p = len(self._c)
        var n = len(self._b)
        var q = index // p
        return q // n, q % n, index % p

    def _row(self, index: Int) -> Self.Row:
        var (i, j, k) = self._coordinates(index)
        return {
            _position(self._a, i),
            _position(self._b, j),
            _position(self._c, k),
        }


def cartesian_triples[
    A: Movable, B: Movable, C: Movable, oa: Origin, ob: Origin, oc: Origin
](
    a: StridedView[A, oa], b: StridedView[B, ob], c: StridedView[C, oc]
) raises ViewError -> _RowView[_Product3[A, B, C, oa, ob, oc]]:
    """Borrow all triples in nested-loop order. Any empty factor gives no rows.

    Require stable inputs and a representable product. Rows alias the
    original cells. Construction, copying, indexing and steps cost O(1).
    """
    var n = cartesian_size(len(a), len(b), len(c))
    return {{a.copy(), b.copy(), c.copy()}, n}


def cartesian_triples[
    A: Movable, B: Movable, C: Movable, oa: Origin, ob: Origin, oc: Origin
](a: Span[A, oa], b: Span[B, ob], c: Span[C, oc]) raises ViewError -> _RowView[
    _Product3[A, B, C, oa, ob, oc]
]:
    """Borrow three spans with the strided overload's rules and O(1) costs."""
    return cartesian_triples(
        StridedView(a, 1), StridedView(b, 1), StridedView(c, 1)
    )


def cartesian_index[
    A: Movable, B: Movable, C: Movable, oa: Origin, ob: Origin, oc: Origin
](
    view: _RowView[_Product3[A, B, C, oa, ob, oc]], i: Int, j: Int, k: Int
) raises ViewError -> Int:
    """Check three coordinates then flatten in O(1). No cells are read."""
    var n = len(view._source._b)
    var p = len(view._source._c)
    _coordinate(i, len(view._source._a))
    _coordinate(j, n)
    _coordinate(k, p)
    return (i * n + j) * p + k


def cartesian_coordinates[
    A: Movable, B: Movable, C: Movable, oa: Origin, ob: Origin, oc: Origin
](
    view: _RowView[_Product3[A, B, C, oa, ob, oc]], index: Int
) raises ViewError -> Tuple[Int, Int, Int]:
    """Recover three coordinates in O(1). Empty views admit no index."""
    _coordinate(index, len(view))
    return view._source._coordinates(index)


@inline(.always)
def _product_page[
    d: DType, F: def[w: Int](Int, Int) -> SIMD[d, w], //, width: Int
](
    total: Int,
    columns: Int,
    start: Int,
    output: MutSpan[Scalar[d], _],
    group: F,
) raises ViewError -> Int:
    comptime assert width in (
        1,
        2,
        4,
        8,
        16,
        32,
        64,
    ), "invalid projection width"
    var count = _page(total, start, len(output))
    if not count:
        return 0
    var row = start // columns
    var column = start % columns
    var done = 0
    while done < count:
        var stop = done + min(columns - column, count - done)
        comptime if width > 1:
            var dst = output.unsafe_ptr()
            while done <= stop - width:
                # SAFETY: stop is within the destination and this
                # logical row. Neither the load nor store crosses it.
                dst.unsafe_store[width=width](done, group[width](row, column))
                column += width
                done += width
        while done < stop:
            output[done] = group[1](row, column)
            column += 1
            done += 1
        row += 1
        column = 0
    return count


def project_product_into[
    a: DType,
    b: DType,
    d: DType,
    oa: Origin,
    ob: Origin,
    P: LanePairTransform,
    //,
    width: Int = 1,
](
    view: _RowView[_Product[Scalar[a], Scalar[b], oa, ob]],
    output: MutSpan[Scalar[d], _],
    operation: P,
    *,
    start: Int = 0,
) raises ViewError -> Int:
    """Project pairs into disjoint output, returning the number written.

    Require a pure scalar-equivalent operation. Validate start in
    [0,len(view)] before writing. Empty pages read nothing. O(1+k)
    work for k results, O(width) scratch and no invalidation.
    """
    comptime assert (
        a == P.Left and b == P.Right and d == P.Output
    ), "projection dtypes must match"
    var x = rebind[_LaneInput[P.Left, ImmOrigin(oa)]](
        _lane_input(view._source._a)
    )
    var y = rebind[_LaneInput[P.Right, ImmOrigin(ob)]](
        _lane_input(view._source._b)
    )

    @inline(.always)
    def group[w: Int](i: Int, j: Int) {x, y, operation} -> SIMD[d, w]:
        return rebind[SIMD[d, w]](
            operation.apply[w](SIMD[P.Left, w](x.read[1](i)), y.read[w](j))
        )

    return _product_page[width](len(view), y.count, start, output, group)


def project_product_into[
    a: DType,
    b: DType,
    c: DType,
    d: DType,
    oa: Origin,
    ob: Origin,
    oc: Origin,
    P: LaneTripleTransform,
    //,
    width: Int = 1,
](
    view: _RowView[_Product3[Scalar[a], Scalar[b], Scalar[c], oa, ob, oc]],
    output: MutSpan[Scalar[d], _],
    operation: P,
    *,
    start: Int = 0,
) raises ViewError -> Int:
    """Project triples with the pair overload's checks, effects and bounds."""
    comptime assert (
        a == P.First and b == P.Second and c == P.Third and d == P.Output
    ), "projection dtypes must match"
    var x = rebind[_LaneInput[P.First, ImmOrigin(oa)]](
        _lane_input(view._source._a)
    )
    var y = rebind[_LaneInput[P.Second, ImmOrigin(ob)]](
        _lane_input(view._source._b)
    )
    var z = rebind[_LaneInput[P.Third, ImmOrigin(oc)]](
        _lane_input(view._source._c)
    )

    @inline(.always)
    def group[w: Int](i: Int, j: Int) {x, y, z, operation} -> SIMD[d, w]:
        return rebind[SIMD[d, w]](
            operation.apply[w](
                SIMD[P.First, w](x.read[1](i // y.count)),
                SIMD[P.Second, w](y.read[1](i % y.count)),
                z.read[w](j),
            )
        )

    return _product_page[width](len(view), z.count, start, output, group)
