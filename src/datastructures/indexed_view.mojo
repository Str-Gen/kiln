"""Borrowed labels for contiguous and strided cells."""

from std.collections import Span
from std.iter import Iterable, IterableOwned, Iterator, StopIteration
from std.math import iota
from .strided_view import StridedView, ViewError, _LaneInput, _lane_input
from .transformed import _LaneKernel, _LaneMap
from .zip_view import LanePairTransform


@fieldwise_init
struct IndexedCell[mut: Bool, //, T: Movable, origin: Origin[mut=mut]](
    Copyable, Movable
):
    """An owned label and a borrow of one cell, even for move-only T.

    Copying copies the label and aliases the cell. Keep the owner
    stable until all entries and derived references are dead.
    """

    var index: Int
    var _cell: Pointer[Self.T, Self.origin]

    def value(self) -> ref[Self.origin] Self.T __accesses(none Self.origin):
        """Borrow in O(1). Mutability comes from the source."""
        return self._cell[]


@fieldwise_init
struct _Labels[mut: Bool, //, T: Movable, origin: Origin[mut=mut]](
    Iterator, Movable
):
    comptime Element = IndexedCell[Self.T, Self.origin]

    var _view: StridedView[Self.T, Self.origin]
    var _base: Int
    var _i: Int

    def bounds(self) -> Tuple[Int, Optional[Int]] __accesses(none Self.origin):
        var remaining = self._view._count - self._i
        return remaining, {remaining}

    def __next__(
        mut self,
    ) raises StopIteration -> Self.Element:
        var i = self._i
        if i == self._view._count:
            raise StopIteration()
        self._i += 1
        var position = self._view._start + i * self._view._step
        return {self._base + i, Pointer(to=self._view._data[position])}


struct IndexedView[mut: Bool, //, T: Movable, origin: Origin[mut=mut]](
    Copyable, Iterable, IterableOwned, Movable, Sized
):
    """Label borrowed cells in logical order, retaining the source origin.

    No T is read or copied. Copying, construction, access, iteration
    steps and holding each entry cost O(1) time and space. Empty stops
    immediately. Keep the backing storage live and at fixed position
    throughout all uses of views, iterators and yielded entries.
    """

    comptime IteratorType[
        iterable_mut: Bool, //, iterable_origin: Origin[mut=iterable_mut]
    ]: Iterator = _Labels[Self.T, Self.origin]
    comptime IteratorOwnedType: Iterator = _Labels[Self.T, Self.origin]

    var _view: StridedView[Self.T, Self.origin]
    var _base: Int

    def __init__(
        out self, view: StridedView[Self.T, Self.origin], *, start: Int = 0
    ) raises ViewError:
        """Reject index_overflow if any label would exceed Int.max."""
        if len(view) and start > Int.max - (len(view) - 1):
            raise ViewError.index_overflow
        self._view = view.copy()
        self._base = start

    def __len__(self) -> Int __accesses(none Self.origin):
        """Return the number of cells, independent of the starting label."""
        return self._view._count

    def __getitem__(
        self, i: Int
    ) raises ViewError -> IndexedCell[Self.T, Self.origin]:
        """Require 0 <= i < len(self), regardless of the labels."""
        var p = self._view.offset(i)
        return {self._base + i, Pointer(to=self._view._data[p])}

    def __iter__(ref self) -> Self.IteratorType[origin_of(self)]:
        """Yield borrowed cells from the first label to the last."""
        return {self._view.copy(), self._base, 0}

    def __iter__(var self) -> Self.IteratorOwnedType:
        """Consume this view. The backing borrow survives."""
        return {self._view.copy(), self._base, 0}


def indexed_view[
    T: Movable, o: Origin
](view: StridedView[T, o], *, start: Int = 0) raises ViewError -> IndexedView[
    T, o
]:
    """Borrow in logical order, labeling from start. See IndexedView."""
    return {view, start = start}


def indexed_view[
    T: Movable, o: Origin
](data: Span[T, o], *, start: Int = 0) raises ViewError -> IndexedView[T, o]:
    """Borrow a contiguous span with the same checks and costs."""
    return {StridedView[T, o](data, 1), start = start}


@fieldwise_init
struct _Numbered[P: LanePairTransform & Movable & Deinitable, o: ImmOrigin](
    Movable, _LaneKernel
):
    comptime Output = Self.P.Output
    var source: _LaneInput[Self.P.Right, Self.o]
    var base: Int
    var op: Self.P

    @inline(.always)
    def run[w: Int](self, i: Int) -> SIMD[Self.Output, w]:
        comptime assert Self.P.Left == DType.int, "label dtype must be Int"
        var labels = iota[.int, w](self.base + i)
        return self.op.apply[w](
            rebind[SIMD[Self.P.Left, w]](labels), self.source.read[w](i)
        )


def indexed_lanes[
    d: DType,
    o: Origin,
    P: LanePairTransform & Movable & Deinitable,
    //,
    width: Int = 1,
](view: IndexedView[Scalar[d], o], var op: P) -> _LaneMap[
    width, _Numbered[P, ImmOrigin(o)]
]:
    """Apply a pure transform to (Int label, value) on demand.

    Keep the source unchanged. Empty stops immediately. Same widths
    and collect() behavior as transform_lanes. O(width) state and
    worst-case work per pull, O(n+1) total work, no allocation by
    the iterator. Only form labels belonging to the view.
    """
    comptime assert (
        P.Left == DType.int and d == P.Right
    ), "indexed input dtypes must match"
    var source = rebind[_LaneInput[P.Right, ImmOrigin(o)]](
        _lane_input(view._view)
    )
    return {{source, view._base, op^}, len(view)}


@fieldwise_init
struct _Projection[
    T: Movable,
    o: Origin,
    U: Movable & Deinitable,
    F: def(Int, T) raises -> U,
](Movable, Sized):
    """Retryable projection. A failed operation leaves its index current."""

    var _source: IndexedView[Self.T, Self.o]
    var _function: Self.F
    var _i: Int

    def position(self) -> Int:
        """Return the number of committed steps from zero in O(1)."""
        return self._i

    def __len__(self) -> Int:
        """Return the remaining length in O(1), including a failed item."""
        return len(self._source) - self._i

    def pull(mut self) raises -> Optional[Self.U]:
        """Call once and advance only on success. Return None at the end.

        A failed attempt can have side effects. O(1) plus callback costs.
        """
        if self._i == len(self._source):
            return None
        var item = self._source[self._i]
        var result = self._function(item.index, item.value())
        self._i += 1
        return Optional[Self.U](result^)

    def skip(mut self) -> Bool:
        """Skip a single item without a call in O(1). False at the end."""
        if self._i == len(self._source):
            return False
        self._i += 1
        return True


def project_indexed[
    T: Movable,
    o: Origin,
    U: Movable & Deinitable,
    //,
    F: def(Int, T) raises -> U,
](view: IndexedView[T, o], var function: F) -> _Projection[T, o, U, F]:
    """Take a fallible callback for lazy projection by label and borrowed value.

    Keep the view's storage and captured origins live throughout use.
    Construction takes O(1) plus moving the callback. Empty never calls.
    Use pull and skip as described in docs/zip-adapters.md.
    """
    return {view.copy(), function^, 0}
