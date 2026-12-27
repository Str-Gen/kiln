"""Checked integer wire fields over borrowed bytes. See docs/endian.md."""
from std.bit import byte_swap
from std.collections import ImmSpan, MutSpan
from std.memory import bitcast
from std.sys import Endian, bit_width_of


enum EndianError(Equatable, ImplicitlyCopyable, Writable):
    """Field or buffer errors. Failure leaves all bytes unchanged."""

    case out_of_bounds
    case out_of_range
    case partial_field


def _check[d: DType, bits: Int](length: Int, offset: Int) raises EndianError:
    comptime assert (
        d == DType.uint16
        or d == DType.int16
        or d == DType.uint32
        or d == DType.int32
        or d == DType.uint64
        or d == DType.int64
        or d == DType.uint128
        or d == DType.int128
    )
    comptime assert bits == bit_width_of[d]() or (
        bits == 24 and bit_width_of[d]() == 32
    )
    if offset < 0 or offset > length - bits // 8:
        raise EndianError.out_of_bounds


def load_integer[
    dtype: DType, order: Endian, *, bits: Int = bit_width_of[dtype]()
](data: ImmSpan[UInt8, _], offset: Int = 0) raises EndianError -> Scalar[dtype]:
    """Read one signed or unsigned 16/32/64/128-bit scalar in O(1) time and space.

    Set bits=24 on a 32-bit type for sign or zero extension. Negative
    offsets and missing bytes raise out_of_bounds. No mutation or retention.
    """
    _check[dtype, bits](len(data), offset)
    comptime n = bits // 8
    comptime size = bit_width_of[dtype]() // 8
    var lanes = SIMD[.uint8, size](0)
    comptime if bits == 24 and dtype == DType.int32:
        comptime high = 0 if order == Endian.big else 2
        if data[offset + high] >= 128:
            lanes = SIMD[.uint8, size](255)
    comptime for i in range(n):
        comptime wire = i if order == Endian.little else n - 1 - i
        comptime native = i if Endian.native() == Endian.little else size - 1 - i
        lanes[native] = data[offset + wire]
    return bitcast[dtype, 1](lanes)


def store_integer[
    dtype: DType, order: Endian, *, bits: Int = bit_width_of[dtype]()
](
    data: MutSpan[UInt8, _], value: Scalar[dtype], offset: Int = 0
) raises EndianError:
    """Write just the requested field in O(1) time and space. No escaping borrow.

    Same widths and bounds as load_integer. Missing bytes or invalid
    offsets raise out_of_bounds before 24-bit range checks (out_of_range).
    No byte changes on failure.
    """
    _check[dtype, bits](len(data), offset)
    comptime if bits == 24:
        comptime if dtype == DType.int32:
            if value < -8388608 or value > 8388607:
                raise EndianError.out_of_range
        else:
            if value > 16777215:
                raise EndianError.out_of_range
    comptime n = bits // 8
    comptime size = bit_width_of[dtype]() // 8
    var lanes = bitcast[.uint8, size](value)
    comptime for i in range(n):
        comptime wire = i if order == Endian.little else n - 1 - i
        comptime native = i if Endian.native() == Endian.little else size - 1 - i
        data[offset + wire] = lanes[native]


def swap_byte_order[
    bits: Int, width: Int = 1
](data: MutSpan[UInt8, _]) raises EndianError:
    """Reverse each field in place. O(n+1) time and constant scratch.

    Width counts fields and must be a positive power of two. The default
    and all 24-bit conversions are scalar. O(width) temporary bytes.
    Empty is valid. Reject incomplete fields with partial_field before
    changing any bytes. No escaping borrow.
    """
    comptime assert (
        bits == 16 or bits == 24 or bits == 32 or bits == 64 or bits == 128
    )
    comptime n = bits // 8
    if len(data) % n:
        raise EndianError.partial_field
    comptime assert width > 0 and (width & (width - 1)) == 0
    var end = 0
    comptime if width > 1 and bits != 24:
        comptime d = DType.uint16 if bits == 16 else DType.uint32 if bits == 32 else DType.uint64 if bits == 64 else DType.uint128
        comptime block = n * width
        end = len(data) - len(data) % block
        var ptr = data.unsafe_ptr()
        for i in range(0, end, block):
            # SAFETY: [i,i+block) is complete. Both accesses use UInt8
            # alignment. Only register values are cast to wider lanes.
            var raw = ptr.unsafe_load[width=block](i)
            var fields = bitcast[d, width](raw)
            ptr.unsafe_store[width=block](
                i, bitcast[.uint8, block](byte_swap(fields))
            )
    for i in range(end, len(data), n):
        comptime for j in range(n // 2):
            var tmp = data[i + j]
            data[i + j] = data[i + n - 1 - j]
            data[i + n - 1 - j] = tmp
