"""Fused ordered prefix scans on borrowed spans, finite iterators or SIMD lanes."""

from std.collections import ImmSpan
from std.iter import Iterator, StopIteration
from std.sys import size_of
from .monoid import LaneMonoid, Monoid
from .scan import _append_prefix, _prefix_blocks
from .strided_view import StridedView, ViewError, _LaneInput, _lane_input
from .transformed import LaneTransform, _Unary


def _mapped[
    T: Movable, //, M: Monoid, inclusive: Bool
](data: ImmSpan[T, _], op: Some[def(T) -> M.Value], var acc: M.Value) -> List[
    M.Value
]:
    var result = List[M.Value](capacity=len(data))
    for i in range(len(data)):
        _append_prefix[M, inclusive](result, acc, op(data[i]))
    return result^


def _mapped[
    I: Iterator, //, M: Monoid, inclusive: Bool
](mut source: I, op: Some[def(I.Element) -> M.Value], var acc: M.Value) -> List[
    M.Value
] where conforms_to(I.Element, Deinitable):
    var result = List[M.Value]()
    while True:
        try:
            var x = next(source)
            _append_prefix[M, inclusive](result, acc, op(x))
        except StopIteration:
            break
    return result^


def _mapped_lanes[
    d: DType,
    o: ImmOrigin,
    P: LaneTransform & Movable & Deinitable,
    //,
    M: LaneMonoid,
    inclusive: Bool,
    width: Int,
](
    source: _LaneInput[d, o], var op: P, initial: M.Value
) raises ViewError -> List[M.Value]:
    comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid scan width"
    comptime assert P.Input == d, "scan input dtype must match"
    comptime assert M.Value == Scalar[M.dtype], "scan value must match dtype"
    if source.count > Int.max // size_of[M.Value]():
        raise ViewError.size_overflow
    var kernel = _Unary[P, o](rebind[_LaneInput[P.Input, o]](source), op^)
    return rebind_var[List[M.Value]](
        _prefix_blocks[M, inclusive, width](
            kernel, source.count, rebind[Scalar[M.dtype]](initial)
        )
    )


def transform_inclusive_scan[
    T: Movable, //, M: Monoid
](
    data: ImmSpan[T, _],
    op: Some[def(T) -> M.Value],
    initial: M.Value = M.identity(),
) -> List[M.Value]:
    """Own seeded left folds of mapped items through each position.

    Borrow the input. Call op once per item in order, even the last.
    Empty gives an empty list. Require a representable output and
    intermediate results. O(n+1) time and owned output, O(1) scratch
    for constant-cost mappings, combines and copies.
    """
    return _mapped[M, True](data, op, initial.copy())


def transform_inclusive_scan[
    I: Iterator, //, M: Monoid
](
    mut source: I,
    op: Some[def(I.Element) -> M.Value],
    initial: M.Value = M.identity(),
) -> List[M.Value] where conforms_to(I.Element, Deinitable):
    """Consume through first exhaustion, folding through each item.

    Same conditions and costs as the span overload plus the pulls.
    Output appends are amortized O(1). No retained input buffer.
    """
    return _mapped[M, True](source, op, initial.copy())


def transform_inclusive_scan[
    d: DType,
    P: LaneTransform & Movable & Deinitable,
    //,
    M: LaneMonoid,
    width: Int = 1,
](
    data: ImmSpan[Scalar[d], _], var op: P, initial: M.Value = M.identity()
) raises ViewError -> List[M.Value]:
    """Own seeded prefixes through each mapped item without materializing the map.

    Read only. Empty returns empty. Require LaneMonoid laws and a
    pure transform, with a matching output dtype. Width is a power
    of two in [1,64]. O(n+1) work and output at fixed width, O(width)
    scratch. Reject an unrepresentable result size before reading.
    """
    return _mapped_lanes[M, True, width](_lane_input(data), op^, initial)


def transform_inclusive_scan[
    d: DType,
    P: LaneTransform & Movable & Deinitable,
    //,
    M: LaneMonoid,
    width: Int = 1,
](
    view: StridedView[Scalar[d], _], var op: P, initial: M.Value = M.identity()
) raises ViewError -> List[M.Value]:
    """Scan in logical order with the same SIMD requirements and bounds."""
    return _mapped_lanes[M, True, width](_lane_input(view), op^, initial)


def transform_exclusive_scan[
    T: Movable, //, M: Monoid
](
    data: ImmSpan[T, _],
    op: Some[def(T) -> M.Value],
    initial: M.Value = M.identity(),
) -> List[M.Value]:
    """Own seeded left folds of mapped items before each position.

    Borrow the input. Call op once per item in order, even the last.
    Empty gives an empty list. Require a representable output and
    intermediate results. O(n+1) time and owned output, O(1) scratch
    for constant-cost mappings, combines and copies.
    """
    return _mapped[M, False](data, op, initial.copy())


def transform_exclusive_scan[
    I: Iterator, //, M: Monoid
](
    mut source: I,
    op: Some[def(I.Element) -> M.Value],
    initial: M.Value = M.identity(),
) -> List[M.Value] where conforms_to(I.Element, Deinitable):
    """Consume through first exhaustion, folding before each item.

    Same conditions and costs as the span overload plus the pulls.
    Output appends are amortized O(1). No retained input buffer.
    """
    return _mapped[M, False](source, op, initial.copy())


def transform_exclusive_scan[
    d: DType,
    P: LaneTransform & Movable & Deinitable,
    //,
    M: LaneMonoid,
    width: Int = 1,
](
    data: ImmSpan[Scalar[d], _], var op: P, initial: M.Value = M.identity()
) raises ViewError -> List[M.Value]:
    """Own seeded prefixes before each mapped item without materializing the map.

    Read only. Empty returns empty. Require LaneMonoid laws and a
    pure transform, with a matching output dtype. Width is a power
    of two in [1,64]. O(n+1) work and output at fixed width, O(width)
    scratch. Reject an unrepresentable result size before reading.
    """
    return _mapped_lanes[M, False, width](_lane_input(data), op^, initial)


def transform_exclusive_scan[
    d: DType,
    P: LaneTransform & Movable & Deinitable,
    //,
    M: LaneMonoid,
    width: Int = 1,
](
    view: StridedView[Scalar[d], _], var op: P, initial: M.Value = M.identity()
) raises ViewError -> List[M.Value]:
    """Scan in logical order with the same SIMD requirements and bounds."""
    return _mapped_lanes[M, False, width](_lane_input(view), op^, initial)
