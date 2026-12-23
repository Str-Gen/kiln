"""Checked integer logarithm and representable powers of two."""

from std.bit import log2_floor
from std.sys import bit_width_of


def checked_integer_log2[dtype: DType, //](value: Scalar[dtype]) raises -> Int:
    """Return floor(log2(value)), rejecting nonpositive input.

    Supports signed and unsigned 8/16/32/64-bit integers. O(1) time and space.
    No allocation or mutation.
    """
    comptime assert dtype.is_integral() and 8 <= bit_width_of[dtype]() <= 64
    if value <= 0:
        raise Error("integer logarithm requires positive input")
    return Int(log2_floor(value))


def power_of_two_bounds[
    dtype: DType, //
](value: Scalar[dtype],) raises -> Tuple[Scalar[dtype], Scalar[dtype]]:
    """Return inclusive lower and upper powers of two in the input type.

    Reject nonpositive inputs or unrepresentable upper powers. Same supported
    types as checked_integer_log2. O(1) time and space, no allocation.
    """
    comptime top = bit_width_of[dtype]() - 1 - Int(dtype.is_signed())
    var exponent = checked_integer_log2(value)
    var lower = Scalar[dtype](UInt64(1) << UInt64(exponent))
    if lower == value:
        return lower, lower
    if exponent == top:
        raise Error("upper power of two does not fit the input type")
    return lower, lower << Scalar[dtype](1)
