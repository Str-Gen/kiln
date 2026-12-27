"""Borrowed joins, strided windows and projections of pairs."""

from std.builtin.rebind import downcast
from std.collections import Span, ImmSpan
from std.iter import Iterable, Iterator, StopIteration
from .strided_view import StridedView, ViewError


@fieldwise_init
struct _Seam[T: Movable, oa: Origin, ob: Origin](Copyable, Movable):
    var a: Span[Self.T, Self.oa]
    var b: Span[Self.T, Self.ob]
    var i: Int

    def bounds(
        self,
    ) -> Tuple[Int, Optional[Int]] __accesses(none Self.oa, none Self.ob):
        var n = self.a.__len__() + self.b.__len__() - self.i
        return n, {n}

    @inline(.always)
    def __next__(
        mut self,
    ) raises StopIteration -> ref[Self.oa, Self.ob] Self.T __accesses(
        none Self.oa, none Self.ob
    ):
        var i = self.i
        if i == self.a.__len__() + self.b.__len__():
            raise StopIteration()
        self.i += 1
        if i < self.a.__len__():
            return self.a[i]
        return self.b[i - self.a.__len__()]


@fieldwise_init
struct _ReadJoin[T: Copyable, oa: Origin, ob: Origin](
    Copyable, Iterator, Movable
):
    comptime Element = Self.T
    var cursor: _Seam[Self.T, Self.oa, Self.ob]

    def bounds(
        self,
    ) -> Tuple[Int, Optional[Int]] __accesses(none Self.oa, none Self.ob):
        return self.cursor.bounds()

    def __next__(
        mut self,
    ) raises StopIteration -> ref[Self.oa, Self.ob] Self.T __accesses(
        none Self.oa, none Self.ob
    ):
        return self.cursor.__next__()


struct JoinedView[T: Movable, oa: Origin, ob: Origin](
    Copyable, Iterable where conforms_to(T, Copyable), Movable, Sized
):
    """Borrow two contiguous spans in succession without copying elements.

    Construction, copying, index access and iterator steps are O(1).
    Both backing stores must remain stable for the lifetime of the view
    and all resulting references. A mixed join is read-only throughout.
    """

    comptime Value = Self.T
    comptime IteratorType[m: Bool, //, o: Origin[mut=m]]: Iterator = _ReadJoin[
        downcast[Self.T, Copyable], Self.oa, Self.ob
    ]
    var _a: Span[Self.T, Self.oa]
    var _b: Span[Self.T, Self.ob]

    def __init__(
        out self, a: Span[Self.T, Self.oa], b: Span[Self.T, Self.ob]
    ) raises ViewError __accesses(none Self.oa, none Self.ob):
        """Reject an unrepresentable total length before borrowing."""
        if a.__len__() > Int.max - b.__len__():
            raise ViewError.size_overflow
        self._a = a
        self._b = b

    def __len__(self) -> Int __accesses(none Self.oa, none Self.ob):
        """Return the sum of both lengths."""
        return self._a.__len__() + self._b.__len__()

    def segments(
        self,
    ) -> Tuple[
        ImmSpan[Self.T, ImmOrigin(Self.oa)], ImmSpan[Self.T, ImmOrigin(Self.ob)]
    ]:
        """Return the two read-only spans for bulk consumers, in O(1)."""
        return self._a.as_imm(), self._b.as_imm()

    @inline(.always)
    def _at(
        self, i: Int
    ) -> ref[Self.oa, Self.ob] Self.T __accesses(none Self.oa, none Self.ob):
        if i < self._a.__len__():
            return self._a[i]
        return self._b[i - self._a.__len__()]

    def __getitem__(
        self, i: Int
    ) raises ViewError -> ref[Self.oa, Self.ob] Self.T __accesses(
        none Self.oa, none Self.ob
    ):
        """Check the logical index before borrowing from either span."""
        if i < 0 or i >= self._a.__len__() + self._b.__len__():
            raise ViewError.index_out_of_bounds
        return self._at(i)

    def __iter__(
        ref self,
    ) -> Self.IteratorType[origin_of(self)] where conforms_to(Self.T, Copyable):
        """Traverse both ranges. Iterator consumers may request owned copies."""
        return {{self._a, self._b, 0}}

    def __iter__(
        ref self,
    ) -> _Seam[Self.T, Self.oa, Self.ob] where not conforms_to(
        Self.T, Copyable
    ):
        """Borrow even move-only cells in direct loops."""
        return {self._a, self._b, 0}


def sliced_view[
    T: Movable, oa: Origin, ob: Origin
](
    view: JoinedView[T, oa, ob], start: Int, end: Int
) raises ViewError -> JoinedView[T, oa, ob]:
    """Borrow a logical window, even across the join, in O(1) time and space."""
    if start < 0 or start > end or end > len(view):
        raise ViewError.index_out_of_bounds
    var n = len(view._a)
    return JoinedView(
        view._a[min(n, start) : min(n, end)],
        view._b[max(0, start - n) : max(0, end - n)],
    )


def sliced_view[
    T: Movable, o: Origin
](
    view: StridedView[T, o], start: Int, end: Int
) raises ViewError -> StridedView[T, o]:
    """Borrow logical positions [start,end), keeping step and original offsets.

    Require 0 <= start <= end <= len(view). O(1) time and space. Empty
    slices do not form past-the-end physical offsets. Copies share cells.
    """
    if start < 0 or start > end or end > view._count:
        raise ViewError.index_out_of_bounds
    var result = view.copy()
    result._count = end - start
    if start < end:
        result._start += start * view._step
    return result^


@fieldwise_init
struct _Fields[
    T: Movable & Deinitable, U: Movable & Deinitable, o: Origin, key: Bool
](Copyable, Movable):
    comptime Pair = Tuple[Self.T, Self.U] if Self.key else Tuple[Self.U, Self.T]
    var pairs: Span[Self.Pair, Self.o]
    var i: Int

    def bounds(self) -> Tuple[Int, Optional[Int]] __accesses(none Self.o):
        var n = self.pairs.__len__() - self.i
        return n, {n}

    @inline(.always)
    def __next__(mut self) raises StopIteration -> ref[Self.o] Self.T:
        var i = self.i
        if i == self.pairs.__len__():
            raise StopIteration()
        self.i += 1
        comptime if Self.key:
            return self.pairs[i][0]
        else:
            return self.pairs[i][1]


@fieldwise_init
struct _ReadField[
    T: Copyable & Deinitable, U: Movable & Deinitable, o: Origin, key: Bool
](Copyable, Iterator, Movable):
    comptime Element = Self.T
    var cursor: _Fields[Self.T, Self.U, Self.o, Self.key]

    def bounds(self) -> Tuple[Int, Optional[Int]] __accesses(none Self.o):
        return self.cursor.bounds()

    @inline(.always)
    def __next__(mut self) raises StopIteration -> ref[Self.o] Self.Element:
        return self.cursor.__next__()


@fieldwise_init
struct _Column[
    T: Movable & Deinitable, U: Movable & Deinitable, o: Origin, key: Bool
](Copyable, Iterable where conforms_to(T, Copyable), Movable, Sized):
    comptime Pair = Tuple[Self.T, Self.U] if Self.key else Tuple[Self.U, Self.T]
    comptime IteratorType[
        m: Bool, //, src: Origin[mut=m]
    ]: Iterator = _ReadField[
        downcast[Self.T, Copyable & Deinitable], Self.U, Self.o, Self.key
    ]
    var _pairs: Span[Self.Pair, Self.o]

    def __len__(self) -> Int __accesses(none Self.o):
        return self._pairs.__len__()

    def __getitem__(self, i: Int) raises ViewError -> ref[Self.o] Self.T:
        """Borrow the selected field. Reject an invalid logical index."""
        if i < 0 or i >= self._pairs.__len__():
            raise ViewError.index_out_of_bounds
        comptime if Self.key:
            return self._pairs[i][0]
        else:
            return self._pairs[i][1]

    def __iter__(
        ref self,
    ) -> Self.IteratorType[origin_of(self)] where conforms_to(Self.T, Copyable):
        # Only the selected field needs the Copyable constraint.
        # The tuple representation and storage origin are unchanged.
        comptime Fields = _Fields[
            downcast[Self.T, Copyable & Deinitable], Self.U, Self.o, Self.key
        ]
        return {Fields(rebind[Span[Fields.Pair, Self.o]](self._pairs), 0)}

    def __iter__(
        ref self,
    ) -> _Fields[Self.T, Self.U, Self.o, Self.key] where not conforms_to(
        Self.T, Copyable
    ):
        return {self._pairs, 0}


def map_keys[
    K: Movable & Deinitable, V: Movable & Deinitable, o: Origin
](pairs: Span[Tuple[K, V], o]) -> _Column[K, V, ImmOrigin(o), True]:
    """Borrow read-only first fields of a span of pairs in original order.

    Preserve duplicates and borrow even move-only fields. Construction,
    copies, indexing and each step cost O(1). Keep storage stable.
    """
    return {pairs.as_imm()}


def map_values[
    K: Movable & Deinitable, V: Movable & Deinitable, o: Origin
](pairs: Span[Tuple[K, V], o]) -> _Column[V, K, o, False]:
    """Borrow second fields with source mutability. See map_keys for costs."""
    return {pairs}
