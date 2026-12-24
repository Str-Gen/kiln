"""Inclusive bounds over records and numeric spans."""

from std.bit import count_trailing_zeros
from std.collections import ImmSpan, MutSpan
from std.sys import bit_width_of, simd_width_of
from ._lane_mask import _lane_mask
from .bounds import _ascending


enum ClampError(Equatable, ImplicitlyCopyable, Writable):
    """The upper bound precedes the lower bound or a natural bound is NaN."""

    case invalid_bounds


@inline(.always)
def _check_bounds[T: Comparable](low: T, high: T) raises ClampError:
    if low != low or high != high or high < low:
        raise ClampError.invalid_bounds


def is_clamped[
    T: AnyType
](
    value: T, low: T, high: T, less: Some[def(T, T) -> Bool]
) raises ClampError -> Bool:
    """Would clipping keep the borrowed value under strict weak order less?

    Reject reversed bounds. At most three comparisons, O(1) scratch.
    No mutation, copies or escaping borrows.
    """
    if less(high, low):
        raise ClampError.invalid_bounds
    return not less(value, low) and not less(high, value)


def is_clamped[
    T: Comparable
](value: T, low: T, high: T) raises ClampError -> Bool:
    """Return whether natural-order clipping keeps value, including NaNs.

    Reject reversed or NaN bounds. Constant comparisons and scratch.
    No mutation or retained references.
    """
    _check_bounds(low, high)
    return not (value < low or high < value)


def _first[
    T: AnyType
](values: ImmSpan[T, _], low: T, high: T, less: Some[def(T, T) -> Bool]) -> Int:
    for i in range(len(values)):
        if less(values[i], low) or less(high, values[i]):
            return i
    return len(values)


def first_unclamped[
    T: AnyType
](
    values: ImmSpan[T, _], low: T, high: T, less: Some[def(T, T) -> Bool]
) raises ClampError -> Int:
    """First position that would change, or n. Empty gives zero.

    Check bounds under strict weak order less, then stop at the first
    violation. O(1+i) comparisons for answer i and O(1) scratch. No
    copies, mutation or retained references.
    """
    if less(high, low):
        raise ClampError.invalid_bounds
    return _first(values, low, high, less)


def first_unclamped[
    T: Comparable
](values: ImmSpan[T, _], low: T, high: T) raises ClampError -> Int:
    """As first_unclamped under natural order. Require ordered, non-NaN
    bounds. Skip NaN elements, which are kept unchanged.
    """
    _check_bounds(low, high)
    return _first(values, low, high, _ascending[T])


def _apply[
    T: Copyable & Deinitable
](values: MutSpan[T, _], low: T, high: T, less: Some[def(T, T) -> Bool]):
    for i in range(len(values)):
        if less(values[i], low):
            values[i] = low.copy()
        elif less(high, values[i]):
            values[i] = high.copy()


def clamp_range[
    T: Copyable & Deinitable
](
    values: MutSpan[T, _], low: T, high: T, less: Some[def(T, T) -> Bool]
) raises ClampError:
    """Clip in place under strict weak order less, retaining ties.

    Reject reversed bounds before mutation. Empty is a no-op. Copy a
    bound once per replaced element, releasing the old value. Storage
    stays fixed. O(1+n) comparisons and O(1) scratch elements.
    """
    if less(high, low):
        raise ClampError.invalid_bounds
    _apply(values, low, high, less)


def clamp_range[
    T: Copyable & Deinitable & Comparable
](values: MutSpan[T, _], low: T, high: T) raises ClampError:
    """As clamp_range under natural order, preserving NaN elements.

    Reject reversed or NaN bounds even for empty input.
    """
    _check_bounds(low, high)
    _apply(values, low, high, _ascending[T])


def _copy_range[
    T: Copyable & Deinitable
](
    values: ImmSpan[T, _], low: T, high: T, less: Some[def(T, T) -> Bool]
) -> List[T]:
    var result = List[T](capacity=len(values))
    for value in values:
        if less(value, low):
            result.append(low.copy())
        elif less(high, value):
            result.append(high.copy())
        else:
            result.append(value.copy())
    return result^


def clamped_range[
    T: Copyable & Deinitable
](
    values: ImmSpan[T, _], low: T, high: T, less: Some[def(T, T) -> Bool]
) raises ClampError -> List[T]:
    """Copy the clipped sequence under strict weak order less, retaining ties.

    Reject reversed bounds, then copy one result per input. No mutation
    or escaping borrow. Empty returns an empty list. O(1+n) comparisons,
    n copies and O(1) scratch beyond owned output.
    """
    if less(high, low):
        raise ClampError.invalid_bounds
    return _copy_range(values, low, high, less)


def clamped_range[
    T: Copyable & Deinitable & Comparable
](values: ImmSpan[T, _], low: T, high: T) raises ClampError -> List[T]:
    """As clamped_range under natural order, preserving NaN elements.

    Reject reversed or NaN bounds even for empty input.
    """
    _check_bounds(low, high)
    return _copy_range(values, low, high, _ascending[T])


def _clamp_width[dtype: DType, width: Int]() -> Int:
    comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid clamp width"
    comptime assert dtype in (DType.float32, DType.float64) or (
        dtype.is_integral() and 8 <= bit_width_of[dtype]() <= 64
    ), "invalid clamp element type"
    return width


@inline(.always)
def _clip[
    dtype: DType, w: SIMDLength
](x: SIMD[dtype, w], low: Scalar[dtype], high: Scalar[dtype]) -> SIMD[dtype, w]:
    # Keep the original bits on ties and unordered inputs.
    comptime V = SIMD[dtype, w]
    return x.lt(low).select(V(low), x.gt(high).select(V(high), x))


def clamp_range[
    dtype: DType, //, width: Int
](
    values: MutSpan[Scalar[dtype], _], low: Scalar[dtype], high: Scalar[dtype]
) raises ClampError:
    """Clip numeric elements in place with natural-order clamp_range semantics.

    Use a power of two width in [1,64] for signed/unsigned 8 to 64 bit
    integers, Float32 or Float64. O(n+1) work and O(width) scratch.
    """
    comptime group = _clamp_width[dtype, width]()
    _check_bounds(low, high)
    var ptr = values.unsafe_ptr()
    var i = 0
    comptime for w in [group, 1]:
        while len(values) - i >= w:
            # SAFETY: read and replace exactly the current live
            # block before moving on. Width one covers the tail.
            var x = ptr.unsafe_load[width=w](i)
            ptr.unsafe_store[width=w](i, _clip(x, low, high))
            i += w


def clamped_range[
    dtype: DType, //, width: Int
](
    values: ImmSpan[Scalar[dtype], _], low: Scalar[dtype], high: Scalar[dtype]
) raises ClampError -> List[Scalar[dtype]]:
    """Owned numeric results with natural-order clamped_range semantics.

    Same types and widths as clamp_range. O(n+1) work and O(width)
    scratch in addition to the owned output.
    """
    comptime group = _clamp_width[dtype, width]()
    _check_bounds(low, high)
    # SAFETY: the loops initialize every result slot exactly once
    # without early returns or raises. The input and result are disjoint.
    var result = List[Scalar[dtype]](unsafe_uninit_length=len(values))
    var src = values.unsafe_ptr()
    var dst = result.unsafe_ptr()
    var i = 0
    comptime for w in [group, 1]:
        while len(values) - i >= w:
            var x = src.unsafe_load[width=w](i)
            dst.unsafe_store[width=w](i, _clip(x, low, high))
            i += w
    return result^


def first_unclamped[
    dtype: DType, //, width: Int
](
    values: ImmSpan[Scalar[dtype], _], low: Scalar[dtype], high: Scalar[dtype]
) raises ClampError -> Int:
    """First changed index or n under natural-order first_unclamped semantics.

    Same types and widths as clamp_range. Read fewer than four groups
    past the answer i. O(i+width) work and O(width) scratch.
    """
    comptime group = _clamp_width[dtype, width]()
    _check_bounds(low, high)
    return _first_outside[dtype, group](values, low, high)


@inline(.always)
def _first_outside[
    dtype: DType, group: Int
](
    values: ImmSpan[Scalar[dtype], _], low: Scalar[dtype], high: Scalar[dtype]
) -> Int:
    var p = values.unsafe_ptr()
    var i = 0
    comptime if 1 < group <= simd_width_of[dtype]():
        if len(values) >= group:
            # SAFETY: the first group is complete. Inspect it alone
            # to retain early exit when an error is near the start.
            var head = p.unsafe_load[width=group](0)
            var hit = head.lt(low) | head.gt(high)
            if hit.reduce_or():
                return Int(count_trailing_zeros(_lane_mask(hit)))
            i = group
        # Amortize the horizontal check over four consecutive groups.
        # Revisit the first failing block in index order below.
        while len(values) - i >= 4 * group:
            var changed = SIMD[.bool, group](fill=False)
            comptime for j in range(4):
                # SAFETY: all four groups lie inside the input.
                var x = p.unsafe_load[width=group](i + j * group)
                changed |= x.lt(low) | x.gt(high)
            if changed.reduce_or():
                break
            i += 4 * group
    while len(values) - i >= group:
        # SAFETY: at least width live elements remain starting at i.
        var v = p.unsafe_load[width=group](i)
        var outside = v.lt(low) | v.gt(high)
        if outside.reduce_or():
            return i + Int(count_trailing_zeros(_lane_mask(outside)))
        i += group
    while i < len(values):
        if values[i] < low or values[i] > high:
            return i
        i += 1
    return len(values)
