"""Exact hexadecimal text for finite binary floating-point values."""

from std.builtin.globals import global_constant
from std.bit import count_trailing_zeros, count_leading_zeros
from std.collections import MutSpan, ImmSpan
from std.memory import bitcast
from .integer_text import _count, _write, _eights, _combine, _digit_table
from ._ascii_digits import _digits


union HexFloatError(Equatable, ImplicitlyCopyable, Writable):
    """A hexadecimal floating-point conversion failed."""

    case nonfinite()
    case buffer_too_small(Int)
    case invalid_syntax()
    case out_of_range(Int)


def _width[width: Int]():
    comptime assert width in (1, 4, 8), "invalid hexadecimal float width"


@fieldwise_init
struct _Parts(ImplicitlyCopyable):
    var negative: Bool
    var leading: UInt8
    var fraction: UInt64
    var places: Int
    var exponent: Int
    var digits: Int

    def length(self) -> Int:
        return (
            3
            + Int(self.negative)
            + Int(self.places != 0)
            + self.places
            + self.digits
        )

    def write[width: Int, upper: Bool](self, dst: MutSpan[UInt8, _]):
        # The caller guarantees length() bytes. Integer digit groups
        # fill the entire supplied slice, preserving leading zeros.
        var i = Int(self.negative)
        if self.negative:
            dst[0] = 45
        dst[i] = self.leading + 48
        i += 1
        if self.places:
            dst[i] = 46
            i += 1
            var tail = dst[i : i + self.places]
            comptime if width == 8:
                if self.places < 8:
                    _write[4, upper](self.fraction, 16, tail)
                else:
                    _write[8, upper](self.fraction, 16, tail)
            else:
                _write[width, upper](self.fraction, 16, tail)
            i += self.places
        dst[i] = 80 if upper else 112
        dst[i + 1] = 45 if self.exponent < 0 else 43
        _write[1, False](
            UInt64(abs(self.exponent)), 10, dst[i + 2 : i + 2 + self.digits]
        )


struct _Layout[dtype: DType]:
    comptime short = Self.dtype == DType.float32
    comptime word = DType.uint32 if Self.short else DType.uint64
    comptime sign = 31 if Self.short else 63
    comptime fraction = 23 if Self.short else 52
    comptime bias = 127 if Self.short else 1023
    comptime last = 2 * Self.bias + 1
    comptime places = (Self.fraction + 3) // 4
    comptime capacity = 14 if Self.short else 22


def _parts[dtype: DType](x: Scalar[dtype]) raises HexFloatError -> _Parts:
    comptime assert dtype in (
        DType.float32,
        DType.float64,
    ), "expected binary32 or binary64"
    comptime F = _Layout[dtype]
    var bits = UInt64(bitcast[F.word](x))
    var field = Int((bits >> UInt64(F.fraction)) & UInt64(F.last))
    if field == F.last:
        raise HexFloatError.nonfinite()
    # Pad the raw fraction below its least significant bit to a whole nibble.
    var fraction = (bits & ((UInt64(1) << UInt64(F.fraction)) - 1)) << UInt64(
        4 * F.places - F.fraction
    )
    var exponent = max(field, 1) - F.bias
    var places = 0
    if fraction:
        var drop = Int(count_trailing_zeros(fraction)) // 4
        places = F.places - drop
        fraction >>= UInt64(4 * drop)
    elif field == 0:
        exponent = 0
    return _Parts(
        bits >> UInt64(F.sign) != 0,
        UInt8(field != 0),
        fraction,
        places,
        exponent,
        _count(UInt64(abs(exponent)), 10),
    )


def hex_float_string[
    dtype: DType, //, width: Int = 1, upper: Bool = False
](value: Scalar[dtype]) raises HexFloatError -> String:
    """Return owned exact ASCII text for a finite binary32 or binary64 value.

    Preserve signed zero. O(1) work and space for fixed precision.
    Width 1, 4 or 8 bounds the digit group. Use upper for capitals.
    No 0x prefix. Reject infinity and NaN with nonfinite().
    """
    _width[width]()
    var parts = _parts(value)
    var storage = Array[UInt8, _Layout[dtype].capacity](uninitialized=True)
    parts.write[width, upper](Span(storage))
    # Exactly this prefix was filled with ASCII digits and punctuation.
    return String(unsafe_from_utf8=Span(storage)[: parts.length()])


def format_hex_float[
    dtype: DType, //, width: Int = 1, upper: Bool = False
](value: Scalar[dtype], dst: MutSpan[UInt8, _]) raises HexFloatError -> Int:
    """Write the exact ASCII prefix and return its byte length.

    Accept finite binary32 and binary64. Choose width 1, 4 or 8 and
    optional uppercase as for hex_float_string. No terminator or
    retained span. Leave the suffix untouched. A nonfinite value
    takes precedence over buffer_too_small(required), including an
    empty span. Errors change no bytes. O(1) work and scratch.
    """
    _width[width]()
    var parts = _parts(value)
    var n = parts.length()
    if len(dst) < n:
        raise HexFloatError.buffer_too_small(n)
    parts.write[width, upper](dst)
    return n


@fieldwise_init
struct _Mantissa(ImplicitlyCopyable):
    var word: UInt64
    var leading: Int
    var kept: Int
    var sticky: Bool

    @inline(.always)
    def push[w: Int](mut self, digits: UInt64):
        if self.kept == 16:
            self.sticky |= digits != 0
            return
        if self.kept == 0:
            # Leading zero nibbles do not use any of the 16 slots.
            self.word = digits
            self.kept = (67 - Int(count_leading_zeros(digits))) // 4
            self.leading += w - self.kept
            return
        if self.kept + w <= 16:
            self.word = (self.word << UInt64(4 * w)) | digits
            self.kept += w
        else:
            var excess = UInt64(4 * (self.kept + w - 16))
            self.word = (self.word << (UInt64(4 * w) - excess)) | (
                digits >> excess
            )
            self.sticky = digits & ((UInt64(1) << excess) - 1) != 0
            self.kept = 16

    def scan[width: Int](mut self, data: ImmSpan[UInt8, _], mut i: Int):
        comptime if width in (4, 8):
            while len(data) - i >= width:
                # A complete group remains inside the input span.
                var chars = data.unsafe_ptr().unsafe_load[width=width](i)
                if self.kept == 16:
                    # Only validity and the sticky bit still matter.
                    if chars.ne(48).reduce_or():
                        if not _digits[width](chars).lt(16).reduce_and():
                            break
                        self.sticky = True
                    i += width
                    continue
                var digits = _digits[width](chars)
                if not digits.lt(16).reduce_and():
                    break
                comptime if width == 8:
                    self.push[8](
                        _eights[8](rebind[SIMD[.uint8, 8]](digits), 16)[0]
                    )
                else:
                    var pairs = _combine[.uint16, 2, 8](
                        bitcast[.uint16, 2](rebind[SIMD[.uint8, 4]](digits)), 16
                    )
                    self.push[4](
                        UInt64(
                            _combine[.uint32, 1, 16](
                                bitcast[.uint32, 1](pairs), 256
                            )
                        )
                    )
                i += width
        comptime table = _digit_table()
        ref lookup = global_constant[table]()
        while i < len(data):
            var digit = lookup[Int(data[i])]
            if digit >= 16:
                break
            self.push[1](UInt64(digit))
            i += 1


def _exponent(data: ImmSpan[UInt8, _], mut i: Int) -> Int128:
    if i == len(data) or data[i] | 32 != 112:
        return 0
    var j = i + 1
    var minus = j < len(data) and data[j] == 45
    if minus or (j < len(data) and data[j] == 43):
        j += 1
    var start = j
    var value = Int128(0)
    while j < len(data):
        var digit = data[j] - 48
        if digit > 9:
            break
        # A longer exponent cannot be cancelled by any span's radix point.
        if value < Int128(Int.max) * 4 + 4096:
            value = value * 10 + Int128(digit)
        j += 1
    if j != start:
        i = j
    return -value if minus else value


def _rounded[
    dtype: DType
](mantissa: _Mantissa, scale: Int128, end: Int) raises HexFloatError -> UInt64:
    comptime F = _Layout[dtype]
    var zeros = Int(count_leading_zeros(mantissa.word))
    var top = scale + Int128(63 - zeros)
    comptime minimum = 1 - F.bias
    if top > Int128(F.bias) or top < Int128(minimum - F.fraction - 1):
        raise HexFloatError.out_of_range(end)
    var exponent = Int(top)
    var word = mantissa.word << UInt64(zeros)
    # Normalize once, then round directly at the destination spacing.
    # shift == 64 includes the tie exactly halfway to the first subnormal.
    var shift = 63 - F.fraction + max(0, minimum - exponent)
    var half = UInt64(1) << UInt64(shift - 1)
    var rest = word & (half | (half - 1))
    var kept = UInt64(0) if shift == 64 else word >> UInt64(shift)
    if rest > half or (rest == half and (mantissa.sticky or kept & 1 != 0)):
        kept += 1
    # The leading one contributes one unit to the biased exponent.
    # Addition also carries a rounded subnormal into the normal range.
    var bits = (UInt64(max(0, exponent - minimum)) << UInt64(F.fraction)) + kept
    if bits == 0 or bits >= (UInt64(F.last) << UInt64(F.fraction)):
        raise HexFloatError.out_of_range(end)
    return bits


def parse_hex_float[
    dtype: DType, width: Int = 1
](data: ImmSpan[UInt8, _]) raises HexFloatError -> Tuple[Scalar[dtype], Int]:
    """Parse the longest finite hexadecimal prefix, returning value and bytes.

    Binary32 or binary64, nearest with even ties. Optional minus, one or
    more hex digits across an optional point, optional p exponent in
    signed decimal. No leading whitespace, plus or 0x prefix. Empty or
    absent digits raise invalid_syntax(). A nonzero value rounding to zero
    or infinity raises out_of_range(consumed). Exact zero keeps its sign.
    Width 1, 4 or 8 may inspect following bytes within the borrowed span.
    No allocation, retention or mutation. O(1+n) time and O(1) storage.
    """
    comptime assert dtype in (
        DType.float32,
        DType.float64,
    ), "expected binary32 or binary64"
    _width[width]()
    comptime F = _Layout[dtype]
    var negative = len(data) != 0 and data[0] == 45
    var i = Int(negative)
    var m = _Mantissa(0, 0, 0, False)
    # Canonical output has just one digit before the point. Avoid
    # probing across it and rescanning the same bytes in scalar code.
    if len(data) - i >= 2 and data[i + 1] == 46 and data[i] - 48 < 2:
        m.push[1](UInt64(data[i] - 48))
        i += 1
    else:
        m.scan[width](data, i)
    var before = i - Int(negative)
    if i < len(data) and data[i] == 46:
        i += 1
        m.scan[width](data, i)
    if m.leading + m.kept == 0:
        raise HexFloatError.invalid_syntax()
    var exponent = _exponent(data, i)
    var bits = UInt64(negative) << UInt64(F.sign)
    if m.word:
        var scale = exponent + Int128(before - m.leading - m.kept) * 4
        bits |= _rounded[dtype](m, scale, i)
    return bitcast[dtype](Scalar[F.word](bits)), i
