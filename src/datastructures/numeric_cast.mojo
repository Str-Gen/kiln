"""Range-checked integer conversion with directional lane diagnostics."""

from std.bit import count_trailing_zeros
from std.collections import ImmSpan
from std.sys import bit_width_of, size_of
from std.math import isfinite, ldexp
from .clamp_range import _first_outside
from ._lane_mask import _lane_mask
from .integer_rounding import (
    IntegerRounding,
    Truncate,
    RoundDown,
    RoundEven,
    RoundUp,
)


union NumericConversionError(Equatable, ImplicitlyCopyable, Writable):
    """Output size or first failing input position. Scalar index is zero."""

    case size_overflow()
    case negative_overflow(Int)
    case positive_overflow(Int)
    case nonfinite(Int)
    case inexact(Int)


@fieldwise_init
struct CastLanes[dtype: DType, width: Int](ImplicitlyCopyable):
    """Owned conversion result with disjoint masks for active inputs.

    Invalid and inactive positions have value zero. Below and above
    indicate finite results outside the destination interval.
    """

    var values: SIMD[Self.dtype, Self.width]
    var below: SIMD[.bool, Self.width]
    var above: SIMD[.bool, Self.width]
    var nonfinite: SIMD[.bool, Self.width]

    @inline(.always)
    def _check(self, offset: Int) raises NumericConversionError:
        var failed = self.below | self.above | self.nonfinite
        if failed.reduce_or():
            var j = Int(count_trailing_zeros(_lane_mask(failed)))
            if self.below[j]:
                raise NumericConversionError.negative_overflow(offset + j)
            if self.above[j]:
                raise NumericConversionError.positive_overflow(offset + j)
            raise NumericConversionError.nonfinite(offset + j)


@inline(.always)
def _integer_bounds[
    source: DType, target: DType
]() -> Tuple[Scalar[source], Scalar[source]]:
    var lo = Scalar[source].min
    var hi = Scalar[source].max
    # Only emit comparisons for destination bounds that the source
    # can cross. Such bounds are exactly representable in the source.
    comptime in_bits = bit_width_of[source]()
    comptime out_bits = bit_width_of[target]()
    comptime if source.is_signed():
        comptime if not target.is_signed():
            lo = Scalar[source](0)
        elif in_bits > out_bits:
            lo = Scalar[target].min.cast[source]()
    comptime if in_bits - Int(source.is_signed()) > out_bits - Int(
        target.is_signed()
    ):
        hi = Scalar[target].max.cast[source]()
    return lo, hi


@inline(.always)
def _float_bounds[
    source: DType, target: DType, width: Int
]() -> Tuple[
    SIMD[source, width], SIMD[source, width]
] where source.is_floating_point():
    comptime V = SIMD[source, width]
    comptime magnitude = bit_width_of[target]() - Int(target.is_signed())
    # Both endpoints of the half-open interval are exact powers
    # of two (or zero). Converting e.g. UInt64.max to Float64
    # would round the inclusive upper bound up to 2^64.
    var limit = ldexp(V(1), SIMD[.int32, width](Int32(magnitude)))
    var low = -limit if target.is_signed() else V(0)
    return low, limit


def _conversion_types[source: DType, target: DType, width: Int]():
    comptime assert width in (1, 2, 4, 8, 16), "invalid conversion width"
    comptime assert (
        target.is_integral() and 8 <= bit_width_of[target]() <= 64
    ), "conversion target must be an 8 to 64 bit integer"
    comptime if source.is_floating_point():
        comptime assert source in (
            DType.float32,
            DType.float64,
        ), "expected Float32 or Float64"
    else:
        comptime assert (
            source.is_integral() and 8 <= bit_width_of[source]() <= 64
        ), "invalid conversion source"


@inline(.always)
def cast_lanes[
    source: DType,
    width: SIMDLength,
    //,
    target: DType,
    rounding: IntegerRounding = Truncate,
](
    values: SIMD[source, width],
    active: SIMD[.bool, width] = SIMD[.bool, width](fill=True),
) -> CastLanes[target, width]:
    """Convert active lanes into a new group. No mutation or exceptions.

    Use signed or unsigned 8, 16, 32 or 64 bit integers at widths
    1, 2, 4, 8 or 16. Float32 and Float64 inputs use the selected
    rounding policy before checking the destination bounds. Integer
    inputs are exact. Return zero for invalid or inactive lanes. Only
    active lanes can set an error flag. O(width) work and storage.
    """
    _conversion_types[source, target, width]()
    comptime if source.is_floating_point():
        comptime V = SIMD[source, width]
        var (low, limit) = _float_bounds[source, target, width]()
        var finite = isfinite(values)
        var live = active & finite
        var rounded = rounding.apply[source, width](live.select(values, V(0)))
        var below = live & rounded.lt(low)
        var above = live & rounded.ge(limit)
        # Exclude nonfinite and unrepresentable values before the
        # conversion, including in otherwise unobserved lanes.
        var ok = live & rounded.ge(low) & rounded.lt(limit)
        var clean = ok.select(rounded, V(0))
        return {
            clean.cast[target](),
            below,
            above,
            active & ~(ok | below | above),
        }
    else:
        comptime M = SIMD[.bool, width]
        var (lo, hi) = _integer_bounds[source, target]()
        var below = values.lt(lo)
        var above = values.gt(hi)
        var valid = active & ~(below | above)
        var clean = valid.select(values, SIMD[source, width](0))
        return {
            clean.cast[target](),
            below & active,
            above & active,
            M(fill=False),
        }


def checked_cast[
    source: DType, //, target: DType, rounding: IntegerRounding = Truncate
](value: Scalar[source]) raises NumericConversionError -> Scalar[target]:
    """Convert one input to an integer or raise at index zero.

    Use the types and rounding rules of cast_lanes. O(1) work and space.
    No mutation.
    """
    var r = cast_lanes[target, rounding](value)
    r._check(0)
    return r.values


def checked_cast_many[
    source: DType,
    //,
    target: DType,
    width: Int = 1,
    rounding: IntegerRounding = Truncate,
](values: ImmSpan[Scalar[source], _]) raises NumericConversionError -> List[
    Scalar[target]
]:
    """Convert a borrowed span into an independent list, including empty.

    Use the types, widths and rounding rules of cast_lanes. Reject
    output byte count overflow before allocation, then report the
    first invalid index. No partial result escapes.
    O(n) work and output, O(width) scratch.
    """
    _conversion_types[source, target, width]()
    comptime T = Scalar[target]
    var n = len(values)
    if n > Int.max // size_of[T]():
        raise NumericConversionError.size_overflow()
    var src = values.unsafe_ptr()
    comptime if source.is_integral() and width > 1:
        # Validate before allocation. The destination interval is
        # intersected with the source type, so lossless pairs need
        # no scan. Diagnose the first offending scalar only.
        comptime S = Scalar[source]
        var (lo, hi) = _integer_bounds[source, target]()
        if lo != S.min or hi != S.max:
            var k = _first_outside[source, width](values, lo, hi)
            if k != n:
                if values[k] < lo:
                    raise NumericConversionError.negative_overflow(k)
                raise NumericConversionError.positive_overflow(k)
        # SAFETY: all conversions fit. Initialize each slot once,
        # without early exits. Width one handles the final suffix.
        var result = List[T](unsafe_uninit_length=n)
        var dst = result.unsafe_ptr()
        var i = 0
        comptime for w in [width, 1]:
            while n - i >= w:
                var x = src.unsafe_load[width=w](i)
                dst.unsafe_store[width=w](i, x.cast[target]())
                i += w
        return result^
    else:
        var result = List[T](length=n, fill=0)
        var dst = result.unsafe_ptr()
        var i = 0
        comptime for w in [width, 1]:
            while n - i >= w:
                # SAFETY: w elements remain in both live spans.
                var x = src.unsafe_load[width=w](i)
                var y = _checked_group[source, target, w, rounding](x, i)
                dst.unsafe_store[width=w](i, y)
                i += w
        return result^


@inline(.always)
def _checked_group[
    source: DType, target: DType, w: Int, P: IntegerRounding
](x: SIMD[source, w], offset: Int) raises NumericConversionError -> SIMD[
    target, w
]:
    comptime if source.is_floating_point() and w > 1 and (
        P == Truncate or P == RoundEven or P == RoundDown or P == RoundUp
    ):
        # These four IEEE operations preserve nonfinites. Ordered
        # comparisons reject them. Only convert when every lane fits.
        var y = P.apply[source, w](x)
        var (lo, hi) = _float_bounds[source, target, w]()
        var ok = y.ge(lo) & y.lt(hi)
        if not ok.reduce_and():
            _report_bad_group[source, w](y, ok, lo, offset)
        return y.cast[target]()
    else:
        # Keep scalars simple and pass only finite inputs to custom rules.
        var r = cast_lanes[target, P](x)
        r._check(offset)
        return r.values


@inline(.never)
def _report_bad_group[
    source: DType, w: Int
](
    rounded: SIMD[source, w],
    ok: SIMD[.bool, w],
    low: SIMD[source, w],
    offset: Int,
) raises NumericConversionError where source.is_floating_point():
    # The caller observed at least one invalid lane. Unpack only
    # the first of them and never execute its floating-point cast.
    var j = Int(count_trailing_zeros(_lane_mask(~ok)))
    if not isfinite(rounded[j]):
        raise NumericConversionError.nonfinite(offset + j)
    if rounded[j] < low[j]:
        raise NumericConversionError.negative_overflow(offset + j)
    raise NumericConversionError.positive_overflow(offset + j)
