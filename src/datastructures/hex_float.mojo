"""Exact hexadecimal text for finite binary floating-point values."""

from std.bit import count_trailing_zeros
from std.collections import MutSpan
from std.memory import bitcast
from .integer_text import _count, _write


union HexFloatError(Equatable, ImplicitlyCopyable, Writable):
    """A hexadecimal floating-point conversion failed."""

    case nonfinite()
    case buffer_too_small(Int)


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
