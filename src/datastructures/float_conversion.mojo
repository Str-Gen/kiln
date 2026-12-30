"""Finite-range casts to the three IEEE binary floating formats."""

from std.bit import count_leading_zeros, count_trailing_zeros
from std.math import isfinite
from std.sys import bit_width_of
from .numeric_cast import NumericConversionError


enum FloatCastMode(Equatable, ImplicitlyCopyable):
    """Compile-time precision and finite range policy. Reject all nonfinites.

    Nearest accepts in-range rounding, exact rejects it and saturating
    also clips out-of-range values before rounding.
    """

    case nearest
    case exact
    case saturating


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


@inline(.always)
def _lost_precision[
    source: DType, target: DType, w: Int
](x: SIMD[source, w], y: SIMD[target, w]) -> SIMD[.bool, w]:
    # Only called with finite inputs inside the target range.
    comptime bits = bit_width_of[source]()
    comptime precision = DType.mantissa_width[target]() + 1
    comptime if source.is_floating_point():
        comptime if bits > bit_width_of[target]():
            return y.cast[source]().ne(x)
    elif bits - Int(source.is_signed()) > precision:
        # The bit pattern of a signed minimum is its unsigned
        # magnitude as well. Modular negation covers this case.
        var m = x
        comptime if source.is_signed():
            m = x.lt(0).select(-x, x)
        var unused = count_leading_zeros(m) + count_trailing_zeros(m)
        return unused.lt(SIMD[source, w](Scalar[source](bits - precision)))
    return SIMD[.bool, w](fill=False)


def checked_float_cast[
    source: DType, //, target: DType, mode: FloatCastMode = .nearest
](value: Scalar[source]) raises NumericConversionError -> Scalar[target]:
    """Convert a finite scalar to Float16, Float32 or Float64.

    Accept any of those formats or an 8 to 128 bit signed or unsigned
    integer. Reject NaN and infinity with nonfinite(0). Preserve signed
    zero. Clip finite overflow for .saturating, otherwise report
    directional overflow at index zero. Round in range to nearest,
    ties to even. For .exact raise inexact(0) if rounding would
    change the value, including underflow to zero. Return a new
    scalar in O(1) work and space. No mutation.
    """
    _check_types[source, target]()
    comptime if source.is_floating_point():
        if not isfinite(value):
            raise NumericConversionError.nonfinite(0)
    var below, above = _outside[target, source, 1](value)
    if below:
        comptime if mode == FloatCastMode.saturating:
            return -Scalar[target].max_finite
        raise NumericConversionError.negative_overflow(0)
    if above:
        comptime if mode == FloatCastMode.saturating:
            return Scalar[target].max_finite
        raise NumericConversionError.positive_overflow(0)
    var y = value.cast[target]()
    comptime if mode == FloatCastMode.exact:
        if _lost_precision[source, target, 1](value, y):
            raise NumericConversionError.inexact(0)
    return y
