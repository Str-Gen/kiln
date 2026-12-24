"""Compile-time two-word intermediates for checked integral operations."""

from std.sys import bit_width_of


def _twice[dtype: DType]() -> DType:
    comptime assert (
        dtype.is_integral() and 8 <= bit_width_of[dtype]() <= 64
    ), "checked integers require an 8 to 64 bit integer"
    comptime if dtype.is_signed():
        comptime if dtype == DType.int8:
            return DType.int16
        elif dtype == DType.int16:
            return DType.int32
        elif dtype == DType.int32:
            return DType.int64
        else:
            return DType.int128
    else:
        comptime if dtype == DType.uint8:
            return DType.uint16
        elif dtype == DType.uint16:
            return DType.uint32
        elif dtype == DType.uint32:
            return DType.uint64
        else:
            return DType.uint128
