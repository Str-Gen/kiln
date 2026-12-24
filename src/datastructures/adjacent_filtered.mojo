"""Lazy selection by consecutive input pairs."""

from std.collections import ImmSpan
from std.iter import IterableOwned, Iterator, StopIteration
from .filtered import _GroupPredicate, _LaneFilter, _lane_filter
from .strided_view import StridedView, _LaneInput, _lane_input


@fieldwise_init
struct _Adjacent[
    T: Copyable & Deinitable, o: ImmOrigin, P: def(T, T) -> Bool, invert: Bool
](IterableOwned, Iterator, Movable):
    comptime Element = Self.T
    comptime IteratorOwnedType = Self

    var _data: ImmSpan[Self.T, Self.o]
    var _start: Int
    var _step: Int
    var _n: Int
    var _i: Int
    var _predicate: Self.P

    def __iter__(var self) -> Self:
        return self^

    def bounds(self) -> Tuple[Int, Optional[Int]]:
        return Int(self._i == 0 and self._n > 0), {self._n - self._i}

    def __next__(mut self) raises StopIteration -> Self.Element:
        while self._i < self._n:
            var i = self._i
            self._i += 1
            var p = self._start + i * self._step
            if (
                i == 0
                or self._predicate(self._data[p - self._step], self._data[p])
                != Self.invert
            ):
                return self._data[p].copy()
        raise StopIteration()

    def collect(mut self) -> List[Self.Element]:
        """Drain in order, copying each remaining match once.

        O(1+r) work over r remaining positions and O(k) output space
        for k accepted values with amortized O(1) appends. Empty or
        exhausted gives an empty list. No retained temporary buffer.
        """
        var result = List[Self.Element]()
        while True:
            try:
                result.append(next(self))
            except StopIteration:
                return result^


def adjacent_filtered[
    T: Copyable & Deinitable,
    o: ImmOrigin,
    P: def(T, T) -> Bool,
    //,
    include_first: Bool = True,
](data: ImmSpan[T, o], var predicate: P) -> _Adjacent[T, o, P, False]:
    """Borrow without mutation and copy just the selected input values.

    Pass the first value unless include_first is false. For each later
    position ask predicate(previous input, current input) once on demand
    in input order. Empty stops immediately. Keep data and captures
    stable throughout use. O(1) creation and state, O(1+k) work per
    pull examining k positions, excluding predicates and copies.
    """
    return {
        data,
        0,
        1,
        len(data),
        0 if include_first else min(1, len(data)),
        predicate^,
    }


def adjacent_filtered[
    T: Copyable & Deinitable,
    o: Origin,
    P: def(T, T) -> Bool,
    //,
    include_first: Bool = True,
](view: StridedView[T, o], var predicate: P) -> _Adjacent[
    T, ImmOrigin(o), P, False
]:
    """Select in logical order with the same costs and lifetime as a span."""
    return {
        view._data.as_imm(),
        view._start,
        view._step,
        len(view),
        0 if include_first else min(1, len(view)),
        predicate^,
    }


trait LanePairPredicate:
    """Pure binary predicate on matching numeric lanes.

    Return one result per input pair, identical to width one,
    in O(w) work at width w.
    """

    comptime dtype: DType

    def matches[
        w: Int
    ](
        self, previous: SIMD[Self.dtype, w], current: SIMD[Self.dtype, w]
    ) -> SIMD[.bool, w]:
        ...


@fieldwise_init
struct _Neighbors[P: LanePairPredicate & Movable & Deinitable, first: Bool](
    Movable, _GroupPredicate
):
    comptime dtype = Self.P.dtype
    comptime pass_first = Self.first
    var predicate: Self.P

    @inline(.always)
    def mask[
        w: Int
    ](
        self, source: _LaneInput[Self.dtype, _], i: Int, x: SIMD[Self.dtype, w]
    ) -> SIMD[.bool, w]:
        # A nonempty input's first element was already emitted or skipped.
        return self.predicate.matches[w](source.read[w](i - 1), x)


def adjacent_filter_lanes[
    d: DType,
    o: ImmOrigin,
    P: LanePairPredicate & Movable & Deinitable,
    //,
    width: Int = 1,
    include_first: Bool = True,
](data: ImmSpan[Scalar[d], o], var predicate: P) -> _LaneFilter[
    width, _Neighbors[P, include_first], o
]:
    """Select as adjacent_filtered with a pure numeric predicate.

    Use a power of two in [1,64]. Keep the input unchanged while
    borrowed. Load pairs in groups on demand and retain at most
    width-1 future matches. Tail pairs use width one. Empty gives
    no items. O(1+n) time for all n positions, O(width) state.
    One pull can inspect all remaining input. Use collect() to drain.
    """
    return _lane_filter[width, not include_first](
        _lane_input(data), _Neighbors[P, include_first](predicate^)
    )


def adjacent_filter_lanes[
    d: DType,
    o: Origin,
    P: LanePairPredicate & Movable & Deinitable,
    //,
    width: Int = 1,
    include_first: Bool = True,
](view: StridedView[Scalar[d], o], var predicate: P) -> _LaneFilter[
    width, _Neighbors[P, include_first], ImmOrigin(o)
]:
    """Use logical neighbors with the same SIMD requirements and bounds."""
    return _lane_filter[width, not include_first](
        _lane_input(view), _Neighbors[P, include_first](predicate^)
    )
