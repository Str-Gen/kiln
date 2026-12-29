"""Indexed rows over borrowed spans and strided views. See docs/zip-adapters.md."""

from std.iter import Iterable, IterableOwned, Iterator, StopIteration
from .strided_view import StridedView, ViewError, _LaneInput, _lane_input
from .transformed import _LaneKernel, _LaneMap
from .zip_view import LanePairTransform, ZipPolicy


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
struct _Zip[R: _RowSource](Copyable, Iterable, IterableOwned, Movable, Sized):
    """An indexable zip with a shared domain check and exact iterator bounds."""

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
        """Produce one row in O(1) plus element costs. Reject invalid indices.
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


def _padded[
    T: Copyable & Deinitable, o: Origin
](input: StridedView[T, o], fill: T, i: Int) -> T:
    if i >= input._count:
        return fill.copy()
    return input._data[input._start + input._step * i].copy()


@fieldwise_init
struct _Padded[
    A: Copyable & Deinitable,
    B: Copyable & Deinitable,
    oa: Origin,
    ob: Origin,
](Copyable, Movable, _RowSource):
    comptime Row = Tuple[Self.A, Self.B]
    var _a: StridedView[Self.A, Self.oa]
    var _b: StridedView[Self.B, Self.ob]
    var _x: Self.A
    var _y: Self.B

    def _row(self, i: Int) -> Self.Row:
        var a = _padded(self._a, self._x, i)
        return a^, _padded(self._b, self._y, i)


def padded_zip[
    A: Copyable & Deinitable, B: Copyable & Deinitable, oa: Origin, ob: Origin
](
    left: StridedView[A, oa],
    right: StridedView[B, ob],
    *,
    var left_fill: A,
    var right_fill: B,
) -> _Zip[_Padded[A, B, oa, ob]]:
    """Borrow both views and take fills in O(1). Empty only if both are empty.

    Copy one pair per pull up to the longer length, substituting
    each side's fill for missing items. Copies own copies of fills.
    Keep both inputs stationary until the last cursor or view use.
    """
    return {
        {left.copy(), right.copy(), left_fill^, right_fill^},
        max(len(left), len(right)),
    }


def padded_zip[
    A: Copyable & Deinitable, B: Copyable & Deinitable, oa: Origin, ob: Origin
](
    left: Span[A, oa],
    right: Span[B, ob],
    *,
    var left_fill: A,
    var right_fill: B,
) raises ViewError -> _Zip[_Padded[A, B, oa, ob]]:
    """Borrow contiguous spans. Same costs and rules as the strided overload."""
    return padded_zip(
        StridedView(left, 1),
        StridedView(right, 1),
        left_fill=left_fill^,
        right_fill=right_fill^,
    )


@inline(.always)
def _padded_group[
    d: DType, o: ImmOrigin, //, w: Int
](input: _LaneInput[d, o], fill: Scalar[d], i: Int) -> SIMD[d, w]:
    var remaining = input.count - i
    if remaining >= w:
        return input.read[w](i)
    var result = SIMD[d, w](fill)
    comptime if w > 1:
        if remaining > 0:
            # At most one group per side straddles the logical boundary.
            for j in range(remaining):
                result[j] = input.read[1](i + j)
    return result


@fieldwise_init
struct _PaddedLanes[
    P: LanePairTransform & Movable & Deinitable, oa: ImmOrigin, ob: ImmOrigin
](Movable, _LaneKernel):
    comptime Output = Self.P.Output
    var a: _LaneInput[Self.P.Left, Self.oa]
    var b: _LaneInput[Self.P.Right, Self.ob]
    var x: Scalar[Self.P.Left]
    var y: Scalar[Self.P.Right]
    var op: Self.P

    @inline(.always)
    def run[w: Int](self, i: Int) -> SIMD[Self.Output, w]:
        return self.op.apply[w](
            _padded_group[w](self.a, self.x, i),
            _padded_group[w](self.b, self.y, i),
        )


def padded_zip_lanes[
    a: DType,
    b: DType,
    oa: Origin,
    ob: Origin,
    P: LanePairTransform & Movable & Deinitable,
    //,
    width: Int = 1,
](view: _Zip[_Padded[Scalar[a], Scalar[b], oa, ob]], var op: P) -> _LaneMap[
    width, _PaddedLanes[P, ImmOrigin(oa), ImmOrigin(ob)]
]:
    """Apply a pure lane policy to a padded zip. Keep sources unchanged.

    Same widths and collect behavior as zip_lanes. O(width) state
    and worst-case work per pull. Empty stays empty. No reads past
    either side. Use O(1+max(n,m)) total work.
    """
    comptime assert a == P.Left and b == P.Right, "zip input dtypes must match"
    ref p = view._source
    var left = rebind[_LaneInput[P.Left, ImmOrigin(oa)]](_lane_input(p._a))
    var right = rebind[_LaneInput[P.Right, ImmOrigin(ob)]](_lane_input(p._b))
    return {
        {
            left,
            right,
            rebind[Scalar[P.Left]](p._x),
            rebind[Scalar[P.Right]](p._y),
            op^,
        },
        len(view),
    }


@fieldwise_init
struct _Triple[
    A: Movable, B: Movable, C: Movable, oa: Origin, ob: Origin, oc: Origin
](Copyable, Movable):
    """Three borrowed cells. Copies alias the same original positions."""

    var _a: Pointer[Self.A, Self.oa]
    var _b: Pointer[Self.B, Self.ob]
    var _c: Pointer[Self.C, Self.oc]

    def first(
        self,
    ) -> ref[Self.oa] Self.A __accesses(
        none Self.oa, none Self.ob, none Self.oc
    ):
        """Lend the first cell with the first source's mutability in O(1)."""
        return self._a[]

    def second(
        self,
    ) -> ref[Self.ob] Self.B __accesses(
        none Self.oa, none Self.ob, none Self.oc
    ):
        """Lend the second cell with the second source's mutability in O(1)."""
        return self._b[]

    def third(
        self,
    ) -> ref[Self.oc] Self.C __accesses(
        none Self.oa, none Self.ob, none Self.oc
    ):
        """Lend the third cell with the third source's mutability in O(1)."""
        return self._c[]


def _position[
    T: Movable, o: Origin
](view: StridedView[T, o], i: Int) -> Pointer[T, o]:
    return Pointer(to=view._data[view._start + i * view._step])


@fieldwise_init
struct _Columns[
    A: Movable, B: Movable, C: Movable, oa: Origin, ob: Origin, oc: Origin
](Copyable, Movable, _RowSource):
    comptime Row = _Triple[Self.A, Self.B, Self.C, Self.oa, Self.ob, Self.oc]
    var _a: StridedView[Self.A, Self.oa]
    var _b: StridedView[Self.B, Self.ob]
    var _c: StridedView[Self.C, Self.oc]

    def _row(self, i: Int) -> Self.Row:
        return {
            _position(self._a, i),
            _position(self._b, i),
            _position(self._c, i),
        }


def zip_three[
    A: Movable, B: Movable, C: Movable, oa: Origin, ob: Origin, oc: Origin
](
    a: StridedView[A, oa],
    b: StridedView[B, ob],
    c: StridedView[C, oc],
    *,
    policy: ZipPolicy = ZipPolicy.shortest,
) raises ViewError -> _Zip[_Columns[A, B, C, oa, ob, oc]]:
    """Borrow the common prefix in O(1). Any empty column ends it.

    Equal policy rejects length mismatch before access. Rows retain
    each column's origin. Keep all backing storage live and stationary.
    """
    if policy == ZipPolicy.equal and (len(a) != len(b) or len(a) != len(c)):
        raise ViewError.length_mismatch
    return {{a.copy(), b.copy(), c.copy()}, min(len(a), min(len(b), len(c)))}


def zip_three[
    A: Movable, B: Movable, C: Movable, oa: Origin, ob: Origin, oc: Origin
](
    a: Span[A, oa],
    b: Span[B, ob],
    c: Span[C, oc],
    *,
    policy: ZipPolicy = ZipPolicy.shortest,
) raises ViewError -> _Zip[_Columns[A, B, C, oa, ob, oc]]:
    """Borrow three spans with the strided overload's rules and O(1) costs."""
    return zip_three(
        StridedView(a, 1), StridedView(b, 1), StridedView(c, 1), policy=policy
    )
