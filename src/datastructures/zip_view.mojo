"""Two borrowed, independently strided inputs with explicit length policy."""

from std.builtin.rebind import downcast
from std.collections import Span
from std.iter import Iterator, Iterable, IterableOwned, StopIteration
from .strided_view import StridedView, ViewError, _LaneInput, _lane_input
from .transformed import _LaneKernel, _LaneMap


enum ZipPolicy(Equatable, ImplicitlyCopyable, Writable):
    """Stop at the shorter input, or require equal lengths up front."""

    case shortest
    case equal


@fieldwise_init
struct _Pairs[
    left_mut: Bool,
    right_mut: Bool,
    //,
    A: Copyable & Deinitable,
    B: Copyable & Deinitable,
    oa: Origin[mut=left_mut],
    ob: Origin[mut=right_mut],
](Iterator, Movable):
    comptime Element = Tuple[Self.A, Self.B]
    var _left: StridedView[Self.A, Self.oa]
    var _right: StridedView[Self.B, Self.ob]
    var _i: Int
    var _n: Int

    def bounds(self) -> Tuple[Int, Optional[Int]]:
        var remaining = self._n - self._i
        return remaining, {remaining}

    def __next__(mut self) raises StopIteration -> Self.Element:
        var i = self._i
        if i == self._n:
            raise StopIteration()
        self._i += 1
        var a = self._left._start + i * self._left._step
        var b = self._right._start + i * self._right._step
        return self._left._data[a].copy(), self._right._data[b].copy()


struct ZipView[
    left_mut: Bool,
    right_mut: Bool,
    //,
    A: Movable & Deinitable,
    B: Movable & Deinitable,
    oa: Origin[mut=left_mut],
    ob: Origin[mut=right_mut],
](
    Copyable,
    Iterable where conforms_to(A, Copyable) and conforms_to(B, Copyable),
    IterableOwned where conforms_to(A, Copyable) and conforms_to(B, Copyable),
    Movable,
    Sized,
):
    """Pair a common prefix without advancing past either logical end.

    Retain separate borrows, including the mutability of each source.
    Copying the view aliases the same cells. Keep both owners stable
    while borrowed. Construction, copying, indexing and iterator steps
    use O(1) space and work, excluding any requested element copies.
    """

    comptime IteratorType[
        iterable_mut: Bool, //, iterable_origin: Origin[mut=iterable_mut]
    ]: Iterator = _Pairs[
        downcast[Self.A, Copyable & Deinitable],
        downcast[Self.B, Copyable & Deinitable],
        Self.oa,
        Self.ob,
    ]
    comptime IteratorOwnedType: Iterator = Self.IteratorType[Self.oa]

    var _left: StridedView[Self.A, Self.oa]
    var _right: StridedView[Self.B, Self.ob]
    var _n: Int

    def __init__(
        out self,
        a: StridedView[Self.A, Self.oa],
        b: StridedView[Self.B, Self.ob],
        *,
        policy: ZipPolicy = ZipPolicy.shortest,
    ) raises ViewError:
        """Pair up to the shorter length, possibly zero. Reject a mismatch
        under ZipPolicy.equal before reading either input.
        """
        if policy == ZipPolicy.equal and len(a) != len(b):
            raise ViewError.length_mismatch
        self._left = a.copy()
        self._right = b.copy()
        self._n = min(len(a), len(b))

    def __len__(self) -> Int __accesses(none Self.oa, none Self.ob):
        """Return the common prefix length."""
        return self._n

    def left(
        self, i: Int
    ) raises ViewError -> ref[Self.oa] Self.A __accesses(
        none Self.oa, none Self.ob
    ):
        """Borrow the first cell at 0 <= i < len(self), even if move-only."""
        if i < 0 or i >= self._n:
            raise ViewError.index_out_of_bounds
        return self._left[i]

    def right(
        self, i: Int
    ) raises ViewError -> ref[Self.ob] Self.B __accesses(
        none Self.oa, none Self.ob
    ):
        """Borrow the second cell at 0 <= i < len(self), even if move-only."""
        if i < 0 or i >= self._n:
            raise ViewError.index_out_of_bounds
        return self._right[i]

    def __getitem__(
        self, i: Int
    ) raises ViewError -> Tuple[Self.A, Self.B] where conforms_to(
        Self.A, Copyable
    ) and conforms_to(Self.B, Copyable):
        """Copy both items at 0 <= i < len(self) into an owned pair."""
        return self.left(i).copy(), self.right(i).copy()

    def __iter__(
        ref self,
    ) -> Self.IteratorType[origin_of(self)] where conforms_to(
        Self.A, Copyable
    ) and conforms_to(Self.B, Copyable):
        """Iterate in order, copying each pair only when pulled."""
        return {self._left.copy(), self._right.copy(), 0, self._n}

    def __iter__(
        var self,
    ) -> Self.IteratorOwnedType where conforms_to(
        Self.A, Copyable
    ) and conforms_to(Self.B, Copyable):
        """Consume the view, preserving both borrows and the same copy costs."""
        return {self._left.copy(), self._right.copy(), 0, self._n}


def zip_view[
    A: Movable & Deinitable, B: Movable & Deinitable, oa: Origin, ob: Origin
](
    left: Span[A, oa],
    right: Span[B, ob],
    *,
    policy: ZipPolicy = ZipPolicy.shortest,
) raises ViewError -> ZipView[A, B, oa, ob]:
    """Borrow two spans in O(1) work and space without reading any cell.

    Pair the shorter length, possibly zero. Under ZipPolicy.equal reject
    unequal lengths before any read. The ZipView retains both origins.
    """
    return {
        StridedView[A, oa](left, 1),
        StridedView[B, ob](right, 1),
        policy = policy,
    }


def zip_view[
    A: Movable & Deinitable, B: Movable & Deinitable, oa: Origin, ob: Origin
](
    left: StridedView[A, oa],
    right: StridedView[B, ob],
    *,
    policy: ZipPolicy = ZipPolicy.shortest,
) raises ViewError -> ZipView[A, B, oa, ob]:
    """Pair strided views in logical order under the same policy and costs."""
    return {left, right, policy = policy}


trait LanePairTransform:
    """Pure independent operation on two numeric lanes.

    Each output lane equals applying the width-one operation to the
    corresponding two inputs. Use O(w) work at width w.
    """

    comptime Left: DType
    comptime Right: DType
    comptime Output: DType

    def apply[
        w: Int
    ](self, a: SIMD[Self.Left, w], b: SIMD[Self.Right, w]) -> SIMD[
        Self.Output, w
    ]:
        ...


@fieldwise_init
struct _Binary[
    P: LanePairTransform & Movable & Deinitable, oa: ImmOrigin, ob: ImmOrigin
](Movable, _LaneKernel):
    comptime Output = Self.P.Output
    var a: _LaneInput[Self.P.Left, Self.oa]
    var b: _LaneInput[Self.P.Right, Self.ob]
    var op: Self.P

    @inline(.always)
    def run[w: Int](self, i: Int) -> SIMD[Self.Output, w]:
        return self.op.apply[w](self.a.read[w](i), self.b.read[w](i))


def zip_lanes[
    a: DType,
    b: DType,
    oa: Origin,
    ob: Origin,
    P: LanePairTransform & Movable & Deinitable,
    //,
    width: Int = 1,
](view: ZipView[Scalar[a], Scalar[b], oa, ob], var op: P) -> _LaneMap[
    width, _Binary[P, ImmOrigin(oa), ImmOrigin(ob)]
]:
    """Apply a pure lane transform on demand to the borrowed common prefix.

    Keep both inputs unchanged. Same widths and collect() behavior as
    transform_lanes. O(width) state and worst-case work per pull,
    O(1+n) total work, no allocation by the iterator. Empty stops
    immediately. No evaluation beyond the shorter input.
    """
    comptime assert a == P.Left and b == P.Right, "zip input dtypes must match"
    var x = rebind[_LaneInput[P.Left, ImmOrigin(oa)]](_lane_input(view._left))
    var y = rebind[_LaneInput[P.Right, ImmOrigin(ob)]](_lane_input(view._right))
    return {{x, y, op^}, len(view)}
