"""Finite-range casts to the three IEEE binary floating formats."""

from std.math import isfinite
from std.sys import bit_width_of
from .numeric_cast import NumericConversionError


def _check_types[source: DType, target: DType]():
    comptime assert target in (
        DType.float16,
        DType.float32,
        DType.float64,
    ), "destination must be Float16, Float32 or Float64"
    comptime if source.is_floating_point():
        comptime assert source in (
            DType.float16,
            DType.float32,
            DType.float64,
        ), "expected Float16, Float32 or Float64"
    else:
        comptime assert source.is_integral() and bit_width_of[source]() in (
            8,
            16,
            32,
            64,
            128,
        ), "expected an 8 to 128 bit signed or unsigned integer"


@inline(.always)
def _outside[
    target: DType, source: DType, w: Int
](x: SIMD[source, w]) -> Tuple[SIMD[.bool, w], SIMD[.bool, w]]:
    # Check only endpoints that the source can cross. A rounded cast
    # could return a finite result even for an out-of-range integer.
    comptime M = SIMD[.bool, w]
    var below = M(fill=False)
    var above = M(fill=False)
    comptime if source.is_floating_point():
        comptime if bit_width_of[target]() < bit_width_of[source]():
            var limit = Scalar[target].max_finite.cast[source]()
            below = x.lt(-limit)
            above = x.gt(limit)
    elif target == DType.float16:
        comptime if bit_width_of[source]() > 16 and source.is_signed():
            below = x.lt(-65504)
        comptime if bit_width_of[source]() - Int(source.is_signed()) >= 16:
            above = x.gt(65504)
    elif target == DType.float32 and source == DType.uint128:
        above = x.gt(Scalar[source].max << 104)
    return below, above


def checked_float_cast[
    source: DType, //, target: DType
](value: Scalar[source]) raises NumericConversionError -> Scalar[target]:
    """Convert a finite scalar to Float16, Float32 or Float64.

    Accept any of those formats or an 8 to 128 bit signed or unsigned
    integer. Reject NaN and infinity with nonfinite(0). Preserve signed
    zero and allow underflow to signed zero.
    Check the exact input against the finite target interval. Raise
    directional overflow at index zero or round to nearest, ties to
    even. Return a new scalar in O(1) work and space. No mutation.
    """
    _check_types[source, target]()
    comptime if source.is_floating_point():
        if not isfinite(value):
            raise NumericConversionError.nonfinite(0)
    var below, above = _outside[target, source, 1](value)
    if below:
        raise NumericConversionError.negative_overflow(0)
    if above:
        raise NumericConversionError.positive_overflow(0)
    return value.cast[target]()
