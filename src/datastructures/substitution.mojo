"""Bounded generation, lazy substitution and indexed gathers."""

from std.builtin.rebind import downcast
from std.collections import ImmSpan, Span
from std.sys import size_of
from std.iter import Iterable, IterableOwned, Iterator, StopIteration
from .stable_partition import LanePredicate
from .strided_view import ViewError
from .transformed import LaneTransform


@fieldwise_init
struct _Generated[T: Movable, F: def() -> T](IterableOwned, Iterator, Movable):
    comptime Element = Self.T
    comptime IteratorOwnedType = Self
    var _remaining: Int
    var _make: Self.F

    def __iter__(var self) -> Self:
        return self^

    def bounds(self) -> Tuple[Int, Optional[Int]]:
        return self._remaining, {self._remaining}

    @inline(.always)
    def __next__(mut self) raises StopIteration -> Self.Element:
        if self._remaining == 0:
            raise StopIteration()
        self._remaining -= 1
        return self._make()


def generated[
    T: Movable, //, F: def() -> T
](count: Int, var make: F) raises ViewError -> _Generated[T, F]:
    """Own a callback and invoke it once per pull for up to count results.

    Reject negative counts with invalid_start. Never prefetch, even on
    early exit. Transfer each result, including move-only values. Retain
    captured origins. O(1) adapter state and work per call.
    """
    if count < 0:
        raise ViewError.invalid_start
    return {count, make^}


trait _Condition:
    comptime Value: Copyable & Deinitable

    def matches(self, x: Self.Value) -> Bool:
        ...


@fieldwise_init
struct _Equals[T: Equatable & Copyable & Deinitable](Movable, _Condition):
    comptime Value = Self.T
    var target: Self.T

    def matches(self, x: Self.Value) -> Bool:
        return x == self.target


@fieldwise_init
struct _Satisfies[T: Copyable & Deinitable, P: def(T) -> Bool](
    Movable, _Condition
):
    comptime Value = Self.T
    var test: Self.P

    def matches(self, x: Self.Value) -> Bool:
        return self.test(x)


@fieldwise_init
struct _Replaced[S: Iterator, C: _Condition & Movable & Deinitable](
    IterableOwned, Iterator, Movable
) where (S.Element == C.Value):
    comptime Element = Self.C.Value
    comptime IteratorOwnedType = Self
    var _source: Self.S
    var _condition: Self.C
    var _value: Self.Element
    var _done: Bool

    def __iter__(var self) -> Self:
        return self^

    def bounds(self) -> Tuple[Int, Optional[Int]]:
        if self._done:
            return 0, {0}
        return self._source.bounds()

    @inline(.always)
    def __next__(mut self) raises StopIteration -> Self.Element:
        if self._done:
            raise StopIteration()
        try:
            var x = rebind_var[Self.Element](next(self._source))
            if self._condition.matches(x):
                return self._value.copy()
            return x^
        except StopIteration:
            self._done = True
            raise

    def collect(mut self) -> List[Self.Element]:
        """Drain in order. Use O(n) output space for n remaining values."""
        # Cap the initial reservation at 1 MiB for generated or custom sources.
        var out_list = List[Self.Element](
            capacity=min(
                (1 << 20) // max(1, size_of[Self.Element]()), self.bounds()[0]
            )
        )
        while True:
            try:
                out_list.append(next(self))
            except StopIteration:
                return out_list^


def replaced[
    T: Equatable & Copyable & Deinitable
](source: List[T], var old: T, var new: T) -> _Replaced[
    type_of(ImmSpan(source)).IteratorOwnedType, _Equals[T]
]:
    """Borrow list elements and substitute copies of new wherever x == old.

    Own old and new. Test once per pull. Stop permanently at the
    first exhaustion. Keep the underlying storage stable while borrowed.
    O(1) adapter state and work per pull, excluding element operations.
    """
    return {iter(ImmSpan(source)), {old^}, new^, False}


def replaced[
    T: Equatable & Copyable & Deinitable, U: IterableOwned
](var source: U, var old: T, var new: T) -> _Replaced[
    U.IteratorOwnedType, _Equals[T]
] where (U.IteratorOwnedType.Element == T):
    """Consume an iterator or span with the same substitution semantics."""
    return {iter(source^), {old^}, new^, False}


def replaced_if[
    T: Copyable & Deinitable, //, P: def(T) -> Bool
](source: List[T], var test: P, var new: T) -> _Replaced[
    type_of(ImmSpan(source)).IteratorOwnedType, _Satisfies[T, P]
]:
    """Borrow list elements. Test once per pull and copy new for each hit.

    Own test and new. Keep list storage and captures stable while
    borrowed. First exhaustion is permanent. O(1) adapter state and
    work per pull, excluding element and predicate operations.
    """
    return {iter(ImmSpan(source)), {test^}, new^, False}


def replaced_if[
    U: IterableOwned, //, P: def(U.IteratorOwnedType.Element) -> Bool
](
    var source: U, var test: P, var new: U.IteratorOwnedType.Element
) -> _Replaced[
    U.IteratorOwnedType, _Satisfies[U.IteratorOwnedType.Element, P]
] where conforms_to(
    U.IteratorOwnedType.Element, Copyable & Deinitable
):
    """Consume an iterator or span with the same predicate semantics."""
    return {iter(source^), {test^}, new^, False}


@fieldwise_init
struct ReplaceValue[dtype: DType](Copyable, LaneTransform, Movable):
    """Pure equality substitution for transform_lanes on spans and strides.

    Use scalar numeric equality independently in every lane.
    """

    comptime Input = Self.dtype
    comptime Output = Self.dtype
    var target: Scalar[Self.dtype]
    var replacement: Scalar[Self.dtype]

    @inline(.always)
    def apply[w: Int](self, x: SIMD[Self.Input, w]) -> SIMD[Self.Output, w]:
        """Select the replacement for every lane equal to the target."""
        return x.eq(self.target).select(
            SIMD[Self.Output, w](self.replacement), x
        )


@fieldwise_init
struct ReplaceIf[P: LanePredicate & Movable & Deinitable](
    LaneTransform, Movable
):
    """Pure substitution policy for transform_lanes on spans and strides.

    Own the predicate and replacement scalar. Each lane must be
    independent. A pull can evaluate the rest of its SIMD group.
    """

    comptime Input = Self.P.dtype
    comptime Output = Self.P.dtype
    var predicate: Self.P
    var replacement: Scalar[Self.Input]

    @inline(.always)
    def apply[w: Int](self, x: SIMD[Self.Input, w]) -> SIMD[Self.Output, w]:
        """Select the replacement for precisely the matching lanes."""
        return self.predicate.matches[w](x).select(
            SIMD[Self.Output, w](self.replacement), x
        )


@fieldwise_init
struct _Selected[
    mut: Bool, //, T: Movable, origin: Origin[mut=mut], order: Origin
](Copyable, Movable):
    comptime Element = Self.T
    var data: Span[Self.T, Self.origin]
    var indices: List[Int].IteratorType[Self.order]

    def bounds(self) -> Tuple[Int, Optional[Int]] __accesses(none Self.origin):
        return self.indices.bounds()

    def __next__(
        mut self,
    ) raises StopIteration -> ref[Self.origin] Self.T __accesses(
        none Self.origin
    ):
        return self.data[next(self.indices)]


@fieldwise_init
struct _CopySelected[
    mut: Bool, //, T: Copyable, origin: Origin[mut=mut], order: Origin
](Copyable, Iterator, Movable):
    comptime Element = Self.T
    var selected: _Selected[Self.T, Self.origin, Self.order]

    def bounds(self) -> Tuple[Int, Optional[Int]] __accesses(none Self.origin):
        return self.selected.bounds()

    def __next__(
        mut self,
    ) raises StopIteration -> ref[Self.origin] Self.T __accesses(
        none Self.origin
    ):
        return self.selected.__next__()


struct PermutationView[mut: Bool, //, T: Movable, origin: Origin[mut=mut]](
    Copyable, Iterable where conforms_to(T, Copyable), Movable, Sized
):
    """Borrow cells in a checked, possibly repeated or partial index order.

    Own the indices to keep them distinct from writable source cells.
    Preserve source mutability. Copies share cells and copy the plan.
    Construction and copying cost O(m) time for m indices. Storage
    is O(m). Lookups and iterator steps are O(1) plus any value copies.
    Keep the backing storage stable while borrowed.
    """

    comptime IteratorType[
        it_mut: Bool, //, o: Origin[mut=it_mut]
    ]: Iterator = _CopySelected[downcast[Self.T, Copyable], Self.origin, o]
    var _data: Span[Self.T, Self.origin]
    var _order: List[Int]

    def __init__(
        out self, data: Span[Self.T, Self.origin], var indices: List[Int]
    ) raises ViewError:
        """Check every index before exposing a view. Empty is always valid."""
        for j in indices:
            if j < 0 or j >= len(data):
                raise ViewError.index_out_of_bounds
        self._data = data
        self._order = indices^

    def __len__(self) -> Int __accesses(none Self.origin):
        """Return the number of logical positions, counting repetitions."""
        return len(self._order)

    def offset(
        self, i: Int
    ) raises ViewError -> Int __accesses(none Self.origin):
        """Return the source index at a checked logical position."""
        if i < 0 or i >= len(self._order):
            raise ViewError.index_out_of_bounds
        return self._order[i]

    def __getitem__(
        self, i: Int
    ) raises ViewError -> ref[Self.origin] Self.T __accesses(none Self.origin):
        """Borrow a cell at 0 <= i < len(self), writable for mutable data."""
        return self._data[self.offset(i)]

    def __iter__(
        ref self,
    ) -> Self.IteratorType[origin_of(self)] where conforms_to(Self.T, Copyable):
        """Iterate in index order. Trait calls can materialize owned values."""
        return {{self._data, iter(self._order)}}

    def __iter__(
        ref self,
    ) -> _Selected[Self.T, Self.origin, origin_of(self)] where not conforms_to(
        Self.T, Copyable
    ):
        """Borrow in the supplied order. Repeated positions refer to one cell.
        """
        return {self._data, iter(self._order)}
