"""Integer text conversion for radices 2 through 36."""

from std.builtin.globals import global_constant
from std.bit import count_leading_zeros, count_trailing_zeros
from std.collections import ImmSpan, MutSpan
from std.math import iota
from std.memory import bitcast
from std.sys import Endian, bit_width_of
from ._ascii_digits import _digits, _symbols
from .integer_128 import _magnitude


union IntegerTextError(Equatable, ImplicitlyCopyable, Writable):
    """Range includes the entire digit prefix. Space includes the minus sign."""

    case invalid_base()
    case invalid_syntax()
    case out_of_range(Int)
    case buffer_too_small(Int)


def _validate[dtype: DType, width: Int](base: Int) raises IntegerTextError:
    comptime assert (
        dtype.is_integral() and 8 <= bit_width_of[dtype]() <= 128
    ), "integer text requires an 8 to 128 bit integer"
    comptime assert width in (
        1,
        8,
        16,
        32,
    ), "integer text width must be 1, 8, 16 or 32"
    if not 2 <= base <= 36:
        raise IntegerTextError.invalid_base()


@inline(.always)
def _combine[
    dtype: DType, width: Int, bits: Int
](packed: SIMD[dtype, width], radix: UInt64,) -> SIMD[dtype, width]:
    # The first digit in each pair has the higher positional value.
    var lo = packed & SIMD[dtype, width]((1 << bits) - 1)
    var hi = packed >> SIMD[dtype, width](Scalar[dtype](bits))
    comptime if Endian.native() == Endian.little:
        return lo * SIMD[dtype, width](Scalar[dtype](radix)) + hi
    else:
        return hi * SIMD[dtype, width](Scalar[dtype](radix)) + lo


def _eights[
    width: Int
](
    digits: SIMD[DType.uint8, width],
    radix: UInt64,
) -> SIMD[
    DType.uint64, width // 8
]:
    """Reduce groups of eight valid digits in three independent stages."""
    var pairs = _combine[DType.uint16, width // 2, 8](
        bitcast[DType.uint16, width // 2](digits), radix
    )
    var square = radix * radix
    var fours = _combine[DType.uint32, width // 4, 16](
        bitcast[DType.uint32, width // 4](pairs), square
    )
    return _combine[DType.uint64, width // 8, 32](
        bitcast[DType.uint64, width // 8](fours), square * square
    )


def _digit_table() -> Array[UInt8, 256]:
    # Generate the scalar table from the same mapping used by the SIMD blocks.
    var result = Array[UInt8, 256](fill=0)
    for i in range(256):
        result[i] = _digits[1](UInt8(i))
    return result^


def _cutoffs() -> Array[Tuple[UInt128, UInt128], 37]:
    # Maximum prefix whose product with b or b^8 fits before addition.
    var table = Array[Tuple[UInt128, UInt128], 37](
        fill=(UInt128(0), UInt128(0))
    )
    for base in range(2, 37):
        var r = UInt128(base)
        var r4 = r * r * r * r
        table[base] = (UInt128.max // r, UInt128.max // (r4 * r4))
    return table^


@inline(.always)
def _append_digits[
    word: DType, //
](
    mut value: Scalar[word],
    mut overflow: Bool,
    factor: UInt64,
    digits: UInt64,
    limit: Scalar[word],
    cutoff: UInt128,
):
    # For 64-bit prefixes even value*36^8+digits is below 2^106.
    # A full 128-bit prefix needs two additional wrap checks.
    var next = UInt128(value) * UInt128(factor) + UInt128(digits)
    comptime if word == DType.uint128:
        # Products above cutoff are already too large. Once a product
        # fits, an unsigned addition wraps iff its result is below digits.
        overflow = overflow or UInt128(value) > cutoff or next < UInt128(digits)
    overflow = overflow or next > UInt128(limit)
    value = Scalar[word](next)


def parse_integer[
    dtype: DType, width: Int = 1
](
    data: ImmSpan[UInt8, _],
    base: Int = 10,
) raises IntegerTextError -> Tuple[
    Scalar[dtype], Int
]:
    """Read the longest ASCII integer prefix and return (value, byte count).

    Accept both letter cases in bases 2..36. Only signed targets admit
    a leading minus. No whitespace, plus, separators or base prefixes.
    Require at least one digit. On overflow report the entire consumed
    length, including any minus sign. Accept integer widths from 8 to 128 bits.
    Borrow without mutation. O(1 + digits) time at fixed width and O(1)
    scratch. A complete SIMD block may inspect bytes past the delimiter
    within the span, without consuming them.
    """
    _validate[dtype, width](base)
    comptime wide = dtype in (DType.int128, DType.uint128)
    comptime Word = Scalar[DType.uint128 if wide else DType.uint64]
    var cutoff = UInt128(0)
    var cutoff8 = UInt128(0)
    comptime if wide:
        comptime cuts = _cutoffs()
        ref thresholds = global_constant[cuts]()
        cutoff = thresholds[base][0]
        cutoff8 = thresholds[base][1]
    var negative = False
    comptime if dtype.is_signed():
        negative = len(data) > 0 and data[0] == 45
    var i = Int(negative)
    var limit = Word(Scalar[dtype].max) + Word(negative)
    var radix = UInt64(base)
    var value = Word(0)
    var overflow = False
    comptime if width in (8, 16, 32):
        if len(data) - i >= 8:
            var b2 = radix * radix
            var b4 = b2 * b2
            var b8 = b4 * b4
            var src = data.unsafe_ptr()
            # Retry a short or mixed block with complete eights, then
            # finish at most seven digits one at a time.
            comptime for stage in range(1 + Int(width > 8)):
                comptime step = width if stage == 0 else 8
                while i <= len(data) - step:
                    # SAFETY: this full block lies within the input byte span.
                    var c = src.unsafe_load[width=step](i)
                    var digits = c - 48 if base <= 10 else _digits[step](c)
                    if digits.ge(UInt8(base)).reduce_or():
                        break
                    if not overflow:
                        var blocks = _eights[step](digits, radix)
                        comptime for lane in range(step // 8):
                            _append_digits(
                                value,
                                overflow,
                                b8,
                                blocks[lane],
                                limit,
                                cutoff8,
                            )
                    i += step
    comptime table = _digit_table()
    ref entries = global_constant[table]()
    while i < len(data):
        var digit = UInt64(entries[Int(data[i])])
        if digit >= radix:
            break
        _append_digits(value, overflow, radix, digit, limit, cutoff)
        i += 1
    if i == Int(negative):
        raise IntegerTextError.invalid_syntax()
    if overflow:
        raise IntegerTextError.out_of_range(i)
    # Subtract unsigned so the most negative signed value is representable.
    return Scalar[dtype](Word(0) - value if negative else value), i


def _count(value: UInt64, radix: UInt64) -> Int:
    if radix & (radix - 1) == 0:
        var bits = Int(count_trailing_zeros(radix))
        return 1 + (63 - Int(count_leading_zeros(value | 1))) // bits
    if radix == 10:
        var q = value
        var n = 1
        while q >= 100000000:
            q //= 100000000
            n += 8
        if q >= 10000:
            q //= 10000
            n += 4
        if q >= 100:
            q //= 100
            n += 2
        return n + Int(q >= 10)
    # Compare against powers of the base. The last multiply may have
    # no representable result, so check the threshold before multiplying.
    var power = radix
    var maximum = UInt64.max // radix
    var count = 1
    while value >= power:
        count += 1
        if power > maximum:
            break
        power *= radix
    return count


def _write[
    width: Int, upper: Bool
](var value: UInt64, radix: UInt64, dst: MutSpan[UInt8, _],):
    var end = len(dst)
    if radix & (radix - 1) == 0:
        var bits = UInt64(count_trailing_zeros(radix))
        comptime if width > 1:
            if end >= width:
                var ptr = dst.unsafe_ptr()
                comptime V = SIMD[DType.uint64, width]
                var lanes = iota[DType.uint64, width]()
                var start = 0
                while True:
                    var shifts = (V(UInt64(end - start - 1)) - lanes) * bits
                    var digits = ((V(value) >> shifts) & V(radix - 1)).cast[
                        DType.uint8
                    ]()
                    # SAFETY: [start,start+width) is inside dst. The
                    # final block can rewrite identical preceding digits.
                    ptr.unsafe_store[width=width](
                        start, _symbols[width, upper](digits)
                    )
                    if start == end - width:
                        return
                    start = min(start + width, end - width)
        while end > 0:
            end -= 1
            dst[end] = _symbols[1, upper](UInt8(value & (radix - 1)))
            value >>= bits
        return
    if radix == 10:
        comptime if width > 1:
            var out_ptr = dst.unsafe_ptr()
            # One division by 10^8 leaves eight independent positions.
            comptime V = SIMD[DType.uint32, 8]
            var powers = V(10000000, 1000000, 100000, 10000, 1000, 100, 10, 1)
            while end >= 8:
                var block = V(UInt32(value % 100000000))
                value //= 100000000
                var digits = ((block // powers) % 10).cast[DType.uint8]()
                end -= 8
                # SAFETY: output has eight positions before the old end.
                out_ptr.unsafe_store[width=8](end, _symbols[8, upper](digits))
        while end > 0:
            end -= 1
            dst[end] = _symbols[1, upper](UInt8(value % 10))
            value //= 10
        return
    while end > 0:
        end -= 1
        var next = value // radix
        dst[end] = _symbols[1, upper](UInt8(value - next * radix))
        value = next


def format_integer[
    dtype: DType, //, width: Int = 1, upper: Bool = False
](
    value: Scalar[dtype],
    dst: MutSpan[UInt8, _],
    base: Int = 10,
) raises IntegerTextError -> Int:
    """Write minimal ASCII integer text into dst and return its byte length.

    Accept 8 to 128 bit integers and bases 2..36. Use lowercase unless
    upper is True. Write zero as one digit. Include a minus for negatives,
    without padding, prefix or terminator. Leave remaining bytes untouched.
    A short or empty span raises buffer_too_small(required). Any error
    leaves the entire destination unchanged. O(digits) work, O(1) scratch,
    no retained reference. Width is the maximum SIMD group size.
    """
    _validate[dtype, width](base)
    comptime if dtype in (DType.int128, DType.uint128):
        return _write_wide[width, upper](value, dst, base)
    var negative = False
    var magnitude = UInt64(value)
    comptime if dtype.is_signed():
        if value < 0:
            negative = True
            magnitude = UInt64(0) - UInt64(Int64(value))
    var radix = UInt64(base)
    var count = _count(magnitude, radix) + Int(negative)
    if len(dst) < count:
        raise IntegerTextError.buffer_too_small(count)
    if negative:
        dst[0] = 45
    _write[width, upper](magnitude, radix, dst[Int(negative) : count])
    return count


def _group_powers() -> Array[Tuple[UInt64, Int], 37]:
    # Largest base^k representable in a 64-bit word. Generate once,
    # including the digit width for zero padding in lower groups.
    var table = Array[Tuple[UInt64, Int], 37](fill=(UInt64(0), 0))
    for base in range(2, 37):
        var radix = UInt64(base)
        var power = radix
        var k = 1
        while power <= UInt64.max // radix:
            power *= radix
            k += 1
        table[base] = (power, k)
    return table^


def _write_group[
    width: Int, upper: Bool
](value: UInt64, radix: UInt64, dst: MutSpan[UInt8, _]):
    # Short leaders and hexadecimal words can still use eight lanes.
    comptime if width > 8:
        if len(dst) < width:
            _write[8, upper](value, radix, dst)
            return
    _write[width, upper](value, radix, dst)


def _write_wide[
    dtype: DType, //, width: Int, upper: Bool
](
    x: Scalar[dtype], dst: MutSpan[UInt8, _], base: Int
) raises IntegerTextError -> Int:
    comptime assert dtype in (
        DType.int128,
        DType.uint128,
    ), "expected a 128-bit integer"
    var negative = False
    var value: UInt128
    comptime if dtype == DType.int128:
        negative = x < 0
        value = _magnitude(rebind[Int128](x))
    else:
        value = rebind[UInt128](x)
    comptime table = _group_powers()
    ref groups = global_constant[table]()
    var (power, k) = groups[base]
    var radix = UInt64(base)

    # power > UInt64.max / 36 > 2^58, so two divisions suffice
    # to leave a top word below 2^64. Extract low groups first.
    var low = Array[UInt64, 2](fill=0)
    var count = 0
    # In these bases a whole number of digits fills 64 bits.
    # Split directly since the implied group radix 2^64 cannot fit.
    if value > UInt128(UInt64.max) and (base == 2 or base == 4 or base == 16):
        k = 64 // Int(count_trailing_zeros(radix))
        low[0] = UInt64(value)
        value >>= 64
        count = 1
    while value > UInt128(UInt64.max):
        var next: UInt128
        if radix & (radix - 1) == 0:
            next = value >> UInt128(count_trailing_zeros(power))
        elif radix == 10:
            next = value // 10000000000000000000
        else:
            next = value // UInt128(power)
        low[count] = UInt64(value - next * UInt128(power))
        value = next
        count += 1
    var leading = _count(UInt64(value), radix)
    var length = Int(negative) + leading + count * k
    if len(dst) < length:
        raise IntegerTextError.buffer_too_small(length)
    if negative:
        dst[0] = 45
    var start = Int(negative)
    _write_group[width, upper](
        UInt64(value), radix, dst[start : start + leading]
    )
    start += leading
    while count > 0:
        count -= 1
        _write_group[width, upper](low[count], radix, dst[start : start + k])
        start += k
    return length


def integer_string[
    dtype: DType, //, width: Int = 1, upper: Bool = False
](value: Scalar[dtype], base: Int = 10) raises IntegerTextError -> String:
    """Render an Int128 or UInt128 in a runtime base 2..36.

    Use a leading minus for negative values, one digit for zero and
    lowercase letters unless upper is set. No prefix or padding.
    Reject invalid bases. O(d) time and owned bytes for d digits,
    O(1) scratch. Width 1, 8, 16 or 32 bounds the digit group.
    """
    _validate[dtype, width](base)
    var storage = Array[UInt8, 129](uninitialized=True)
    var n = _write_wide[width, upper](value, Span(storage), base)
    # SAFETY: exactly this prefix was filled with ASCII digits and sign.
    return String(unsafe_from_utf8=Span(storage)[:n])
