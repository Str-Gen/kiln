"""ASCII byte-pair conversion without prefixes or separators."""

from std.collections import ImmSpan
from std.memory import bitcast
from std.sys import Endian
from ._ascii_digits import _digits, _symbols


union HexError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid byte or dangling digit at a zero-based offset, or size overflow.
    """

    case invalid_digit(Int)
    case incomplete_byte(Int)
    case length_overflow()


def hex_encode[
    width: Int = 1, upper: Bool = False
](data: ImmSpan[UInt8, _],) raises HexError -> String:
    """Return two ASCII digits per input byte, high nibble first.

    Borrow data without mutation. Return a new string, empty on empty input.
    Select uppercase at compile time. Reject unrepresentable result lengths
    before allocation. O(n) work and output, O(1) scratch for fixed width.
    """
    comptime assert width in (
        1,
        2,
        4,
        8,
        16,
        32,
    ), "hex width must be a power of two through 32"
    var n = len(data)
    if n > Int.max // 2:
        raise HexError.length_overflow()
    # SAFETY: every byte is initialized once to an ASCII digit before
    # exposing the string. The output is never resized during the writes.
    var result = String(unsafe_uninit_length=n * 2)
    var dst = result.unsafe_ptr_mut()
    var i = 0
    comptime if width > 1:
        var src = data.unsafe_ptr()
        while i <= n - width:
            # SAFETY: i+width <= n and 2*(i+width) <= 2*n. Byte loads
            # and stores require no additional alignment.
            var values = src.unsafe_load[width=width](i).cast[DType.uint16]()
            var high = values >> 4
            var low = values & 15
            var packed: SIMD[DType.uint16, width]
            comptime if Endian.native() == Endian.little:
                packed = high | (low << 8)
            else:
                packed = (high << 8) | low
            var pairs = bitcast[DType.uint8, 2 * width](packed)
            dst.unsafe_store[width=2 * width](
                2 * i, _symbols[2 * width, upper](pairs)
            )
            i += width
    while i < n:
        # SAFETY: the two bytes of pair i are inside the result.
        dst.unsafe_store(2 * i, _symbols[1, upper](data[i] >> 4))
        dst.unsafe_store(2 * i + 1, _symbols[1, upper](data[i] & 15))
        i += 1
    return result^


def hex_decode[
    width: Int = 1
](text: ImmSpan[UInt8, _],) raises HexError -> List[UInt8]:
    """Decode consecutive ASCII hex pairs, accepting either case.

    Borrow the input for this call. Return a new list, empty on empty input.
    Report the first invalid digit before a dangling valid final digit.
    No whitespace or prefix. O(n) work and output, O(1) additional scratch
    for fixed width. On failure discard the private partial result.
    """
    comptime assert width in (
        1,
        2,
        4,
        8,
        16,
        32,
    ), "hex width must be a power of two through 32"
    var n = len(text) // 2
    var result = List[UInt8](length=n, fill=0)
    var i = 0
    comptime if width > 1:
        var src = text.unsafe_ptr()
        var dst = result.unsafe_ptr()
        while i <= n - width:
            # SAFETY: a full group contains 2*width initialized bytes.
            var chars = src.unsafe_load[width=2 * width](2 * i)
            var digits = _digits[2 * width](chars)
            if digits.ge(16).reduce_or():
                for j in range(2 * width):
                    if digits[j] >= 16:
                        raise HexError.invalid_digit(2 * i + j)
            var pairs = bitcast[DType.uint16, width](digits)
            var bytes: SIMD[DType.uint16, width]
            comptime if Endian.native() == Endian.little:
                bytes = (pairs << 4) | (pairs >> 8)
            else:
                bytes = (pairs >> 4) | (pairs & 15)
            # SAFETY: i+width <= n. Truncation retains the two nibbles.
            dst.unsafe_store[width=width](i, bytes.cast[DType.uint8]())
            i += width
    while i < n:
        var high = _digits[1](text[2 * i])
        if high >= 16:
            raise HexError.invalid_digit(2 * i)
        var low = _digits[1](text[2 * i + 1])
        if low >= 16:
            raise HexError.invalid_digit(2 * i + 1)
        result[i] = (high << 4) | low
        i += 1
    if len(text) % 2:
        if _digits[1](text[2 * n]) >= 16:
            raise HexError.invalid_digit(2 * n)
        raise HexError.incomplete_byte(2 * n)
    return result^
