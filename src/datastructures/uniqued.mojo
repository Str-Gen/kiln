"""Lazy first representatives of consecutive runs."""

from std.collections import ImmSpan
from .adjacent_filtered import (
    _Adjacent,
    _Neighbors,
    LanePairPredicate,
    adjacent_filter_lanes,
)
from .filtered import _LaneFilter
from .strided_view import StridedView


def _equal[T: Equatable](a: T, b: T) -> Bool:
    return a == b


def uniqued[
    T: Copyable & Deinitable, o: ImmOrigin, P: def(T, T) -> Bool
](data: ImmSpan[T, o], var same: P) -> _Adjacent[T, o, P, True]:
    """Copy the first value and each value different from the prior input.

    Call same(previous, current) once per examined pair, in order on
    demand. Use an equivalence relation for equivalence classes. Keep
    data and captures stable while borrowed. Empty yields nothing.
    O(1) construction and state. A pull examining k positions costs
    O(k+1), excluding calls and copies. Use collect() to drain.
    """
    return {data, 0, 1, len(data), 0, same^}


def uniqued[
    T: Copyable & Deinitable & Equatable,
    o: ImmOrigin,
](data: ImmSpan[T, o]) -> _Adjacent[T, o, type_of(_equal[T]), True]:
    """Use equality on neighbors. Preserve the first zero and every NaN."""
    return uniqued(data, _equal[T])


def uniqued[
    T: Copyable & Deinitable, o: Origin, P: def(T, T) -> Bool
](view: StridedView[T, o], var same: P) -> _Adjacent[T, ImmOrigin(o), P, True]:
    """Use logical neighbors with the same bounds and lifetime as a span."""
    return {view._data.as_imm(), view._start, view._step, len(view), 0, same^}


def uniqued[
    T: Copyable & Deinitable & Equatable,
    o: Origin,
](view: StridedView[T, o]) -> _Adjacent[
    T, ImmOrigin(o), type_of(_equal[T]), True
]:
    """Compare consecutive logical values for equality as in the span overload.
    """
    return uniqued(view, _equal[T])


@fieldwise_init
struct _Different[d: DType](Copyable, LanePairPredicate):
    comptime dtype = Self.d

    @inline(.always)
    def matches[
        w: Int
    ](self, previous: SIMD[Self.d, w], current: SIMD[Self.d, w]) -> SIMD[
        .bool, w
    ]:
        return previous.ne(current)


def unique_lanes[
    d: DType, o: ImmOrigin, //, width: Int = 1
](data: ImmSpan[Scalar[d], o]) -> _LaneFilter[
    width, _Neighbors[_Different[d], True], o
]:
    """Select numeric run heads, preserving every NaN and the first zero.

    Borrow without mutation. Empty yields nothing. Use a power of
    two in [1,64]. O(1) construction, O(width) state and O(n+1)
    total work. One pull can inspect all remaining input or buffer
    width-1 future matches. Use collect() to drain.
    """
    return adjacent_filter_lanes[width](data, _Different[d]())


def unique_lanes[
    d: DType, o: Origin, //, width: Int = 1
](view: StridedView[Scalar[d], o]) -> _LaneFilter[
    width, _Neighbors[_Different[d], True], ImmOrigin(o)
]:
    """Compare logical neighbors with the same SIMD requirements and bounds."""
    return adjacent_filter_lanes[width](view, _Different[d]())
