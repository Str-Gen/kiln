"""Finite decimal conversion with exact rounding. See docs/decimal.md."""

from std.bit import count_leading_zeros
from std.builtin.globals import global_constant
from std.collections import Array, ImmSpan
from std.memory import bitcast


union DecimalError(Equatable, ImplicitlyCopyable, Writable):
    """No decimal prefix, or a nonzero prefix rounding to zero or infinity.

    The payload of out_of_range is the length of the entire decimal prefix.
    """

    case invalid_syntax()
    case out_of_range(Int)


comptime _SIGN = UInt64(1) << 63
comptime _INFINITY = UInt64(0x7FF0000000000000)
comptime _DIGITS = 800
comptime _Wide = SIMD[DType.int128, 1]


struct _Natural(Movable):
    """Unsigned base 2^32, low word first, canonical zero has one word.

    Only for bounded decimal conversion. See docs/decimal.md for the
    capacity proof. All factors are positive and shifts are nonnegative.
    """

    var words: Array[UInt32, 96]
    var length: Int

    def __init__(out self, value: UInt64):
        self.words = {fill = 0}
        self.words[0] = UInt32(value)
        self.words[1] = UInt32(value >> 32)
        self.length = 1 + Int(self.words[1] != 0)

    def bits(self) -> Int:
        return 32 * self.length - Int(
            count_leading_zeros(self.words[self.length - 1])
        )

    def order(self, other: Self) -> Int:
        if self.length != other.length:
            return self.length - other.length
        for i in reversed(range(self.length)):
            if self.words[i] != other.words[i]:
                return Int(self.words[i]) - Int(other.words[i])
        return 0

    def scale(mut self, factor: UInt32, add: UInt32 = 0):
        var carry = UInt64(add)
        for i in range(self.length):
            var product = UInt64(self.words[i]) * UInt64(factor) + carry
            self.words[i] = UInt32(product)
            carry = product >> 32
        if carry:
            self.words[self.length] = UInt32(carry)
            self.length += 1

    def shift(mut self, amount: Int):
        if amount == 0:
            return
        var whole = amount // 32
        var tail = amount % 32
        if tail:
            self.scale(UInt32(1) << UInt32(tail))
        if whole:
            for i in reversed(range(self.length)):
                self.words[i + whole] = self.words[i]
            for i in range(whole):
                self.words[i] = 0
            self.length += whole

    def times_five(mut self, power: Int):
        for _ in range(power // 13):
            self.scale(1220703125)
        var factor: UInt32 = 1
        for _ in range(power % 13):
            factor *= 5
        if factor != 1:
            self.scale(factor)

    def subtract(mut self, other: Self):
        """Require self >= other. Subtract low to high with one bit of borrow.
        """
        var borrow = 0
        for i in range(self.length):
            var v = Int(self.words[i]) - borrow
            if i < other.length:
                v -= Int(other.words[i])
            self.words[i] = UInt32(v)
            borrow = Int(v < 0)
        while self.length > 1 and self.words[self.length - 1] == 0:
            self.length -= 1


@fieldwise_init
struct _Prefix(ImplicitlyCopyable):
    var negative: Bool
    var leading: UInt64
    var digits: Int
    var power: Int
    var sticky: Bool
    var consumed: Int


def _digit(c: UInt8) -> Bool:
    return c >= 48 and c <= 57


def _exponent(data: ImmSpan[UInt8, _], start: Int) -> Tuple[_Wide, Int]:
    """Ignore an incomplete exponent. Clamp only beyond possible cancellation.
    """
    if start == len(data) or (data[start] != 69 and data[start] != 101):
        return 0, start
    var i = start + 1
    var negative = i < len(data) and data[i] == 45
    if negative or (i < len(data) and data[i] == 43):
        i += 1
    if i == len(data) or not _digit(data[i]):
        return 0, start
    var magnitude = _Wide(0)
    var limit = _Wide(Int.max) + 4096
    while i < len(data) and _digit(data[i]):
        if magnitude < limit:
            magnitude = magnitude * 10 + _Wide(data[i] - 48)
        i += 1
    return -magnitude if negative else magnitude, i


def _scan(data: ImmSpan[UInt8, _]) raises DecimalError -> _Prefix:
    var negative = len(data) > 0 and data[0] == 45
    var i = Int(negative)
    var digits = 0
    var point = -1
    var zeros = 0
    var kept = 0
    var leading = UInt64(0)
    var sticky = False
    while i < len(data):
        var c = data[i]
        if _digit(c):
            digits += 1
            if kept == 0 and c == 48:
                zeros += 1
            elif kept < _DIGITS:
                if kept < 19:
                    leading = leading * 10 + UInt64(c - 48)
                kept += 1
            else:
                sticky = sticky or c != 48
        elif c == 46 and point < 0:
            point = digits
        else:
            break
        i += 1
    if digits == 0:
        raise DecimalError.invalid_syntax()
    if point < 0:
        point = digits
    var (e, end) = _exponent(data, i)
    if kept == 0:
        return _Prefix(negative, 0, 0, 0, False, end)
    # Position of the most significant digit relative to the point.
    var order = e + _Wide(point - zeros - 1)
    if order < -324 or order > 308:
        raise DecimalError.out_of_range(end)
    return _Prefix(negative, leading, kept, Int(order) + 1 - kept, sticky, end)


def _coefficient(data: ImmSpan[UInt8, _], token: _Prefix) -> _Natural:
    var value = _Natural(token.leading)
    if token.digits <= 19:
        return value^
    # Revisit the mantissa only for long coefficients. The prefix already
    # contains its first 19 significant digits. Stop before any exponent.
    var count = 0
    var factor: UInt32 = 1
    var rest: UInt32 = 0
    for c in data:
        if not _digit(c) or (count == 0 and c == 48):
            continue
        count += 1
        if count <= 19:
            continue
        factor *= 10
        rest = rest * 10 + UInt32(c - 48)
        if factor == 1000000000 or count == token.digits:
            value.scale(factor, rest)
            factor = 1
            rest = 0
        if count == token.digits:
            break
    return value^


def _round_bits(
    data: ImmSpan[UInt8, _], token: _Prefix
) raises DecimalError -> UInt64:
    # Exact value before discarded digits is (a / b) * 2^power.
    var a = _coefficient(data, token)
    var b = _Natural(1)
    if token.power >= 0:
        a.times_five(token.power)
    else:
        b.times_five(-token.power)

    # Align top bits and normalize to 1 <= a/b < 2.
    var shift = a.bits() - b.bits()
    if shift > 0:
        b.shift(shift)
    else:
        a.shift(-shift)
    var exponent = token.power + shift
    if a.order(b) < 0:
        a.scale(2)
        exponent -= 1
    if exponent > 1023 or exponent < -1075:
        raise DecimalError.out_of_range(token.consumed)

    # Extract the leading bit and up to 52 fraction bits by long division.
    # Subnormals have fewer bits. At exponent -1075 the quotient is zero.
    var q = UInt64(0)
    for _ in range(min(53, exponent + 1075)):
        q <<= 1
        if a.order(b) >= 0:
            a.subtract(b)
            q += 1
        a.scale(2)
    # a is twice the remainder. Any later nonzero digit breaks an exact tie.
    var cmp = a.order(b)
    if cmp > 0 or (cmp == 0 and (token.sticky or (q & 1) != 0)):
        q += 1
    var bits = (UInt64(max(-1022, exponent) + 1022) << 52) + q
    if bits == 0 or bits >= _INFINITY:
        raise DecimalError.out_of_range(token.consumed)
    return bits


comptime _POWERS = [
    Float64(1e0),
    Float64(1e1),
    Float64(1e2),
    Float64(1e3),
    Float64(1e4),
    Float64(1e5),
    Float64(1e6),
    Float64(1e7),
    Float64(1e8),
    Float64(1e9),
    Float64(1e10),
    Float64(1e11),
    Float64(1e12),
    Float64(1e13),
    Float64(1e14),
    Float64(1e15),
    Float64(1e16),
    Float64(1e17),
    Float64(1e18),
    Float64(1e19),
    Float64(1e20),
    Float64(1e21),
    Float64(1e22),
]


def _parse_decimal[
    short: Bool
](data: ImmSpan[UInt8, _]) raises DecimalError -> Tuple[Float64, Int]:
    var token = _scan(data)
    var bits = _SIGN if token.negative else UInt64(0)
    if token.digits == 0:
        return bitcast[.float64](bits), token.consumed
    comptime if short:
        # Both operands are exact binary64 values. The one operation
        # below rounds once, using the default nearest-even FP mode.
        if (
            token.digits <= 16
            and token.leading <= UInt64(1) << 53
            and abs(token.power) <= 22
        ):
            var x = Float64(token.leading)
            var scale = global_constant[_POWERS]()[abs(token.power)]
            var value = x / scale if token.power < 0 else x * scale
            return -value if token.negative else value, token.consumed
    bits |= _round_bits(data, token)
    return bitcast[.float64](bits), token.consumed


def parse_decimal(
    data: ImmSpan[UInt8, _]
) raises DecimalError -> Tuple[Float64, Int]:
    """Read the longest finite ASCII decimal prefix and its byte count.

    Optional minus, digits with at most one point, and optional E/e, sign
    and digits. At least one mantissa digit is required. No leading plus,
    whitespace, NaN or infinity. Incomplete exponents are left unconsumed.
    Require the default round-to-nearest, ties-to-even FP mode. Preserve signed zero. Empty or malformed
    input raises invalid_syntax. Nonzero rounding to zero or infinity
    raises out_of_range(consumed). Borrow without mutation or retention.
    Worst-case O(n+1) time for n bytes, constant space, no heap allocation.
    """
    return _parse_decimal[True](data)
