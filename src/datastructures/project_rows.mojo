"""Bounded scalar and numeric row projections. See docs/zip-adapters.md."""

from std.collections import MutSpan
from ._row_view import _RowSource, _RowView
from .strided_view import ViewError, _lane_input, _LaneInput
from .zip_adapters import _PaddedThree, _padded_group


def _page(n: Int, start: Int, capacity: Int) raises ViewError -> Int:
    if start < 0 or start > n:
        raise ViewError.invalid_start
    return min(n - start, capacity)


def project_rows_into[
    R: _RowSource, T: Movable & Deinitable
](
    view: _RowView[R],
    output: MutSpan[T, _],
    transform: Some[def(R.Row) raises -> T],
    *,
    start: Int = 0,
) raises -> Int:
    """Write one bounded page in order. Return the number of replacements.

    Require disjoint initialized output and 0 <= start <= len(view).
    No calls for an empty page. Preserve the completed prefix on
    error and leave later slots untouched. Keep sources stationary.
    O(1+k) work plus k row, transform and assignment costs. One
    temporary row and one result suffice.
    """
    var count = _page(len(view), start, len(output))
    for j in range(count):
        var row = view._source._row(start + j)
        var value = transform(row)
        output[j] = value^
    return count


trait LaneTripleTransform:
    """Pure independent transform. Every lane must agree with width one."""

    comptime First: DType
    comptime Second: DType
    comptime Third: DType
    comptime Output: DType

    def apply[
        w: Int
    ](
        self,
        a: SIMD[Self.First, w],
        b: SIMD[Self.Second, w],
        c: SIMD[Self.Third, w],
    ) -> SIMD[Self.Output, w]:
        """Compute w corresponding results with no side effects in O(w)."""
        ...


def project_three_into[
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
    triples: _RowView[
        _PaddedThree[Scalar[a], Scalar[b], Scalar[c], oa, ob, oc]
    ],
    output: MutSpan[Scalar[d], _],
    operation: P,
    *,
    start: Int = 0,
) raises ViewError -> Int:
    """Project a page of padded triples. Return the count written.

    Disjoint output, start and empty behavior as in project_rows_into.
    The operation must agree with independent scalar applications.
    O(1+k) time for k results and O(width) temporary space.
    """
    comptime assert width in (
        1,
        2,
        4,
        8,
        16,
        32,
        64,
    ), "invalid projection width"
    comptime assert (
        a == P.First and b == P.Second and c == P.Third and d == P.Output
    ), "projection dtypes must match"
    var count = _page(len(triples), start, len(output))
    ref source = triples._source
    var u = rebind[_LaneInput[P.First, ImmOrigin(oa)]](
        _lane_input(source._columns._a)
    )
    var v = rebind[_LaneInput[P.Second, ImmOrigin(ob)]](
        _lane_input(source._columns._b)
    )
    var t = rebind[_LaneInput[P.Third, ImmOrigin(oc)]](
        _lane_input(source._columns._c)
    )
    var x = rebind[Scalar[P.First]](source._fills[0])
    var y = rebind[Scalar[P.Second]](source._fills[1])
    var z = rebind[Scalar[P.Third]](source._fills[2])

    @inline(.always)
    def group[w: Int](i: Int) {u, v, t, x, y, z, operation} -> SIMD[d, w]:
        return rebind[SIMD[d, w]](
            operation.apply[w](
                _padded_group[w](u, x, i),
                _padded_group[w](v, y, i),
                _padded_group[w](t, z, i),
            )
        )

    var j = 0
    comptime if width > 1:
        var dst = output.unsafe_ptr()
        while j <= count - width:
            # SAFETY: count never exceeds the output span and all
            # width slots fit. Use the scalar element alignment.
            dst.unsafe_store[width=width](j, group[width](start + j))
            j += width
    while j < count:
        output[j] = group[1](start + j)
        j += 1
    return count
