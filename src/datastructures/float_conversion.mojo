"""Finite-range casts to the three IEEE binary floating formats."""

from std.sys import bit_width_of
from .numeric_cast import NumericConversionError


def _check_types[source: DType, target: DType]():
    comptime assert target in (
        DType.float16,
        DType.float32,
        DType.float64,
    ), "destination must be Float16, Float32 or Float64"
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
    comptime if target == DType.float16:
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
    """Convert an 8 to 128 bit integer to Float16, Float32 or Float64.

    Check the exact input against the finite target interval. Raise
    directional overflow at index zero or round to nearest, ties to
    even. Return a new scalar in O(1) work and space. No mutation.
    """
    _check_types[source, target]()
    var below, above = _outside[target, source, 1](value)
    if below:
        raise NumericConversionError.negative_overflow(0)
    if above:
        raise NumericConversionError.positive_overflow(0)
    return value.cast[target]()
