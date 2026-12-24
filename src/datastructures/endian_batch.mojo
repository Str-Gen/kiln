"""Owned field decoding and all-or-nothing writes to borrowed bytes."""

from std.bit import byte_swap
from std.collections import ImmSpan, MutSpan
from std.memory import bitcast
from std.sys import Endian, bit_width_of, size_of
from .endian import (
    EndianError,
    _field_type,
    _fits_field,
    _load_field,
    _store_field,
)
from ._wire_groups import _ByteRoute, _load_packed, _wire_map, _write_packed


def _check_batch[d: DType, bits: Int, w: Int]():
    _field_type[d, bits]()
    comptime assert w in (1, 2, 4, 8, 16), "invalid wire batch width"


@inline(.always)
def _reorder[
    d: DType, w: SIMDLength, //, order: Endian
](x: SIMD[d, w]) -> SIMD[d, w]:
    comptime if order == Endian.native():
        return x
    else:
        return byte_swap(x)


def load_integers[
    dtype: DType,
    order: Endian,
    width: Int = 1,
    *,
    bits: Int = bit_width_of[dtype](),
](data: ImmSpan[UInt8, _]) raises EndianError -> List[Scalar[dtype]]:
    """Read an entire span of fields as an owned list, including empty.

    Use the types and byte orders of load_integer and widths 1, 2, 4,
    8 or 16. Reject a partial final field before checking output size
    (out_of_bounds). No input mutation or retention. O(n+1) time for
    n fields, n results and O(width) temporary values.
    """
    _check_batch[dtype, bits, width]()
    comptime n = bits // 8
    comptime size = size_of[Scalar[dtype]]()
    if len(data) % n:
        raise EndianError.partial_field
    var count = len(data) // n
    if count > Int.max // size:
        raise EndianError.out_of_bounds
    # SAFETY: all input and size checks preceded allocation. The two
    # loops initialize exactly count slots without raising or escaping.
    var result = List[Scalar[dtype]](unsafe_uninit_length=count)
    var dst = result.unsafe_ptr()
    var i = 0
    comptime if width > 1:
        var src = data.unsafe_ptr()
        while count - i >= width:
            # SAFETY: width complete fields and output slots remain.
            # Only byte-aligned loads access the external data.
            var group: SIMD[dtype, width]
            comptime if size == n:
                var raw = src.unsafe_load[width=n * width](i * n)
                group = _reorder[order](bitcast[dtype, width](raw))
            else:
                var raw = _load_packed[
                    n, size, width, order, _ByteRoute.expand
                ](src, i * n)
                var values = bitcast[dtype, width](raw)
                comptime shift = 8 * (size - n)
                var count_bits = SIMD[dtype, width](Scalar[dtype](shift))
                group = (values << count_bits) >> count_bits
            dst.unsafe_store[width=width](i, group)
            i += width
    while i < count:
        # SAFETY: this live field initializes the next fresh slot.
        dst.unsafe_store(i, _load_field[dtype, order, bits](data, i * n))
        i += 1
    return result^


def _validate_fields[
    dtype: DType, bits: Int, width: Int
](values: ImmSpan[Scalar[dtype], _], room: Int) raises EndianError:
    _check_batch[dtype, bits, width]()
    if room < 0 or len(values) > room // (bits // 8):
        raise EndianError.out_of_bounds
    comptime if bits < bit_width_of[dtype]():
        var i = 0
        comptime for w in [width, 1]:
            while len(values) - i >= w:
                # SAFETY: the complete group lies within values.
                var x = values.unsafe_ptr().unsafe_load[width=w](i)
                if not _fits_field[bits](x).reduce_and():
                    raise EndianError.out_of_range
                i += w


def _store_fields[
    dtype: DType, order: Endian, bits: Int, width: Int
](data: MutSpan[UInt8, _], values: ImmSpan[Scalar[dtype], _], offset: Int):
    # The caller validated the destination and every field. This loop
    # is also used to initialize fresh staging bytes in a record.
    comptime n = bits // 8
    comptime size = size_of[Scalar[dtype]]()
    var i = 0
    comptime if width > 1:
        var src = values.unsafe_ptr()
        var dst = data.unsafe_ptr()
        while len(values) - i >= width:
            # SAFETY: width live input fields and n*width writable
            # bytes remain. No store crosses the end of the group.
            var x = src.unsafe_load[width=width](i)
            comptime if n == size:
                var raw = bitcast[.uint8, n * width](_reorder[order](x))
                dst.unsafe_store[width=n * width](offset + i * n, raw)
            else:
                comptime mask = _wire_map[
                    n, size, width, order, _ByteRoute.pack
                ]()
                var raw = bitcast[.uint8, size * width](x).shuffle[mask=mask]()
                _write_packed[n, size, width](dst, offset + i * n, raw)
            i += width
    while i < len(values):
        _store_field[dtype, order, bits](data, values[i], offset + i * n)
        i += 1


def store_integers[
    dtype: DType,
    order: Endian,
    width: Int = 1,
    *,
    bits: Int = bit_width_of[dtype](),
](
    data: MutSpan[UInt8, _], values: ImmSpan[Scalar[dtype], _], offset: Int = 0
) raises EndianError:
    """Replace consecutive fields starting at a byte offset, without resizing.

    Same widths and formats as load_integers. An empty input fits
    at any offset in [0,len(data)]. Check capacity and offset first
    (out_of_bounds), then every value (out_of_range). Failure leaves
    all bytes untouched. No retained borrow. O(n+1) worst-case work
    and O(width) temporary values for n fields.
    """
    if offset < 0:
        raise EndianError.out_of_bounds
    _validate_fields[dtype, bits, width](values, len(data) - offset)
    _store_fields[dtype, order, bits, width](data, values, offset)
