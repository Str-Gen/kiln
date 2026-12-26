"""Finite decimal conversion with exact rounding. See docs/decimal.md."""

from std.bit import count_leading_zeros, count_trailing_zeros
from std.builtin.globals import global_constant
from std.collections import Array, ImmSpan
from std.memory import bitcast


union DecimalError(Equatable, ImplicitlyCopyable, Writable):
    """Decimal syntax, range or nonfinite formatting error.

    The payload of out_of_range is the length of the entire decimal prefix.
    """

    case invalid_syntax()
    case out_of_range(Int)
    case nonfinite()


comptime _SIGN = UInt64(1) << 63
comptime _INFINITY = UInt64(0x7FF0000000000000)
comptime _DIGITS = 800
comptime _Wide = SIMD[DType.int128, 1]


struct _Natural(Copyable, Movable):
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


def _five_powers() -> Array[UInt64, 28]:
    var result = Array[UInt64, 28](fill=1)
    for i in range(1, 28):
        result[i] = result[i - 1] * 5
    return result^


def _word_bits(m: UInt64, power: Int) -> UInt64:
    # For 1..19 digits and |power|<=27, m*5^27 fits in 127 bits.
    # Split off 2^power and scale the exact ratio to a 53-bit quotient.
    comptime U = SIMD[.uint128, 1]
    comptime powers = _five_powers()
    var factor = global_constant[powers]()[abs(power)]
    var a = U(m)
    var b = UInt64(1)
    if power > 0:
        a *= U(factor)
    else:
        b = factor
    var upper = UInt64(a >> 64)
    var size = (
        128
        - Int(count_leading_zeros(upper)) if upper else 64
        - Int(count_leading_zeros(UInt64(a)))
    )
    var shift = size - (64 - Int(count_leading_zeros(b)))
    if shift >= 0:
        shift -= Int(a < (U(b) << U(shift)))
    else:
        shift -= Int((a << U(-shift)) < U(b))
    var den = U(b)
    if shift <= 52:
        # The shifted numerator is strictly below b*2^53.
        a <<= U(52 - shift)
    else:
        den <<= U(shift - 52)
    var q = a // den
    var twice = (a - q * den) << 1
    if twice > den or (twice == den and (q & 1) != 0):
        q += 1
    return (UInt64(shift + power + 1022) << 52) + UInt64(q)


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
        if token.digits <= 19 and abs(token.power) <= 27:
            bits |= _word_bits(token.leading, token.power)
            return bitcast[.float64](bits), token.consumed
    bits |= _round_bits(data, token)
    return bitcast[.float64](bits), token.consumed


def parse_decimal(
    data: ImmSpan[UInt8, _]
) raises DecimalError -> Tuple[Float64, Int]:
    """Read the longest finite ASCII decimal prefix and its byte count.

    Optional minus, digits with at most one point, and optional E/e, sign
    and digits. At least one mantissa digit is required. No leading plus,
    whitespace, NaN or infinity. Incomplete exponents are left unconsumed.
    Require default nearest-even FP mode. Preserve signed zero. Empty
    or malformed input raises invalid_syntax. Nonzero rounding to zero or infinity
    raises out_of_range(consumed). Borrow without mutation or retention.
    Worst-case O(n+1) time for n bytes, constant space, no heap allocation.
    """
    return _parse_decimal[True](data)


def _scale_interval(mut r: _Natural, mut left: _Natural, mut right: _Natural):
    r.scale(10)
    left.scale(10)
    right.scale(10)


def _shortest(magnitude: UInt64) -> Tuple[Int, Int]:
    """Positive finite bits to shortest integer coefficient and power of ten."""
    var field = Int(magnitude >> 52)
    var m = magnitude & 0xFFFFFFFFFFFFF
    if field:
        m |= UInt64(1) << 52
    var e = max(field, 1) - 1075
    var closed = (m & 1) == 0
    var narrow = field > 1 and m == UInt64(1) << 52

    # In units of 2^(e-2), half an ulp on the right is two. On the left
    # it is one only at a normal binade change above the smallest normal.
    var r = _Natural(m * 4)
    var left = _Natural(UInt64(1 if narrow else 2))
    var right = _Natural(2)
    var den = _Natural(1)
    var order = 63 - Int(count_leading_zeros(m)) + e
    # A close integer estimate of log10(2) suffices. Check both directions.
    var power = (order * 78913) // 262144
    var shift = e - 2 - power
    if shift >= 0:
        r.shift(shift)
        left.shift(shift)
        right.shift(shift)
    else:
        den.shift(-shift)
    if power >= 0:
        den.times_five(power)
    else:
        r.times_five(-power)
        left.times_five(-power)
        right.times_five(-power)
    while r.order(den) < 0:
        _scale_interval(r, left, right)
        power -= 1
    var upper = den.copy()
    upper.scale(10)
    while r.order(upper) >= 0:
        den.scale(10)
        upper.scale(10)
        power += 1

    # Now 1 <= r/den < 10. Only the two neighbors of the exact value
    # on the current decimal grid can be the closest valid candidate.
    var coefficient = 0
    while True:
        coefficient *= 10
        while r.order(den) >= 0:
            r.subtract(den)
            coefficient += 1
        var distance = den.copy()
        distance.subtract(r)
        var lo = r.order(left)
        var hi = distance.order(right)
        var down = lo < 0 or (closed and lo == 0)
        var up = hi < 0 or (closed and hi == 0)
        if down or up:
            var cmp = r.order(distance)
            if up and (
                not down or cmp > 0 or (cmp == 0 and coefficient % 2 == 1)
            ):
                coefficient += 1
            while coefficient % 10 == 0:
                coefficient //= 10
                power += 1
            return coefficient, power
        _scale_interval(r, left, right)
        power -= 1


def _places(var value: Int) -> Int:
    var n = 1
    while value >= 10:
        n += 1
        value //= 10
    return n


def _put_digits(
    mut dest: Array[UInt8, 24], start: Int, var value: Int, n: Int, point: Int
) -> Int:
    var end = start + n + Int(0 < point and point < n)
    var at = end
    for i in reversed(range(n)):
        at -= 1
        dest[at] = UInt8(48 + value % 10)
        value //= 10
        if i == point and point > 0:
            at -= 1
            dest[at] = 46
    return end


def _render(negative: Bool, coefficient: Int, power: Int) -> String:
    # One sign, at most 17 digits and at most five exponent bytes.
    var data = Array[UInt8, 24](fill=0)
    var i = Int(negative)
    if negative:
        data[0] = 45
    var n = _places(coefficient)
    var point = n + power
    var plain = point if power >= 0 else (n + 1 if point > 0 else 2 - power)
    var exponent_size = _places(abs(power))
    if n + 1 + Int(power < 0) + exponent_size < plain:
        i = _put_digits(data, i, coefficient, n, n)
        data[i] = 101
        i += 1
        if power < 0:
            data[i] = 45
            i += 1
        i = _put_digits(data, i, abs(power), exponent_size, exponent_size)
    else:
        if point <= 0:
            data[i] = 48
            data[i + 1] = 46
            i += 2
            for _ in range(-point):
                data[i] = 48
                i += 1
        i = _put_digits(data, i, coefficient, n, point)
        for _ in range(power):
            data[i] = 48
            i += 1
    # SAFETY: exactly data[:i] is filled with ASCII.
    return String(unsafe_from_utf8=Span(data)[:i])


def _short_dyadic(magnitude: UInt64) -> Tuple[Int, Int]:
    """Recognize exact integers below 2^53 or fractions with <=15 digits.

    Return zero as a sentinel for the general interval algorithm.
    """
    var field = Int(magnitude >> 52)
    if field < 1002 or field > 1075:
        return 0, 0
    var m = (magnitude & 0xFFFFFFFFFFFFF) | (UInt64(1) << 52)
    var shift = 1075 - field
    var trim = min(shift, Int(count_trailing_zeros(m)))
    var coefficient = Int(m >> UInt64(trim))
    var power = trim - shift
    for _ in range(-power):
        if coefficient > 199999999999999:
            return 0, 0
        coefficient *= 5
    while coefficient % 10 == 0:
        coefficient //= 10
        power += 1
    return coefficient, power


def _format_decimal[short: Bool](value: Float64) raises DecimalError -> String:
    var bits = bitcast[.uint64](value)
    var magnitude = bits & ~_SIGN
    var negative = (bits & _SIGN) != 0
    if magnitude >= _INFINITY:
        raise DecimalError.nonfinite()
    if magnitude == 0:
        return String("-0") if negative else String("0")
    comptime if short:
        var (small, scale) = _short_dyadic(magnitude)
        if small:
            return _render(negative, small, scale)
    var (coefficient, power) = _shortest(magnitude)
    return _render(negative, coefficient, power)


def format_decimal(value: Float64) raises DecimalError -> String:
    """Return shortest round-tripping decimal digits for a finite binary64.

    Preserve signed zero as 0 or -0. Reject infinities and NaNs with
    nonfinite(). Pick the nearest shortest decimal, ties to even. Use the
    shorter of plain notation with an integer part and integer coefficient
    plus e and a decimal exponent. Prefer plain on ties. The owned ASCII
    result takes at most 23 bytes. O(1) work and space for fixed binary64.
    """
    return _format_decimal[True](value)


def format_scientific(value: Float64) raises DecimalError -> String:
    """Own a normalized scientific field with shortest round-tripping digits.

    Preserve signed zero, one leading digit and a signed exponent with
    at least two digits. Reject nonfinite input. At most 24 ASCII bytes.
    O(1) bounded work and space for binary64.
    """
    var bits = bitcast[.uint64](value)
    var magnitude = bits & ~_SIGN
    if magnitude >= _INFINITY:
        raise DecimalError.nonfinite()
    var negative = (bits & _SIGN) != 0
    if not magnitude:
        return String("-0e+00") if negative else String("0e+00")
    var (coefficient, power) = _short_dyadic(magnitude)
    if not coefficient:
        coefficient, power = _shortest(magnitude)
    var n = _places(coefficient)
    var exponent = power + n - 1
    var data = Array[UInt8, 24](fill=0)
    if negative:
        data[0] = 45
    var i = _put_digits(data, Int(negative), coefficient, n, 1)
    data[i] = 101
    data[i + 1] = 45 if exponent < 0 else 43
    var digits = max(2, _places(abs(exponent)))
    var end = _put_digits(data, i + 2, abs(exponent), digits, digits)
    # SAFETY: the sign, at most 17 digits, point, e, exponent sign and
    # at most three exponent digits initialize exactly this ASCII prefix.
    return String(unsafe_from_utf8=Span(data)[:end])
