"""Owned signed integers with dynamically sized magnitudes."""
from std.hash import Hasher
from std.bit import count_leading_zeros
from std.collections import ImmSpan, Span
from .integer_factors import _magnitude
from ._big_words import (
    _pair_words,
    _unpair_words,
    _trim,
    _compare_words,
    _sum_words,
    _difference_words,
    _product_words,
    _multiply_add_word,
    _divide_word,
)


enum BigIntError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid radix, malformed complete spelling or narrowing failure."""

    case invalid_base
    case invalid_syntax
    case out_of_range


def _digit_value(c: UInt8) -> Int:
    if 48 <= c <= 57:
        return Int(c) - 48
    var letter = c | 32
    if 97 <= letter <= 122:
        return Int(letter) - 87
    return 36


def _group_size(base: Int) -> Tuple[Int, UInt32]:
    # Largest whole number of base digits whose radix fits one word.
    var power = UInt64(base)
    var width = 1
    while power * UInt64(base) <= UInt64(UInt32.max):
        power *= UInt64(base)
        width += 1
    return width, UInt32(power)


def _radix_bits(base: Int) -> Int:
    if base & (base - 1):
        return 0
    return 31 - Int(count_leading_zeros(UInt32(base)))


def _parse_aligned(
    bytes: ImmSpan[UInt8, _], base: Int, bits: Int
) raises BigIntError -> List[UInt32]:
    # The low digit is last. At most 31 old bits and five new bits.
    var words = List[UInt32](capacity=len(bytes) // 6 + 1)
    var carry = UInt64(0)
    var count = 0
    for i in range(len(bytes) - 1, -1, -1):
        var d = _digit_value(bytes[i])
        if d >= base:
            raise BigIntError.invalid_syntax
        carry |= UInt64(d) << UInt64(count)
        count += bits
        if count >= 32:
            words.append(UInt32(carry))
            count -= 32
            carry >>= 32
    if carry:
        words.append(UInt32(carry))
    return words^


def _parse_decimal(bytes: ImmSpan[UInt8, _]) raises BigIntError -> List[UInt32]:
    # Nineteen decimal digits per group. With multiplier M=10^19,
    # x*M+carry < 2^64*M since carry < M.
    var paired = List[UInt64](capacity=len(bytes) // 19 + 1)
    var i = 0
    var stop = 1 + (len(bytes) - 1) % 19
    while i < len(bytes):
        var group = UInt64(0)
        while i < stop:
            var digit = bytes[i]
            if not 48 <= digit <= 57:
                raise BigIntError.invalid_syntax
            group = group * 10 + UInt64(digit - 48)
            i += 1
        var carry = UInt128(group)
        for j in range(len(paired)):
            carry += UInt128(paired[j]) * UInt128(10000000000000000000)
            paired[j] = UInt64(carry)
            carry >>= 64
        if carry:
            paired.append(UInt64(carry))
        stop += 19
    return _unpair_words(paired)


struct BigInt(Boolable, Comparable, Copyable, Hashable, Movable, Writable):
    """Signed integer with owned, normalized 32-bit words.

    Empty magnitude represents zero. Nonempty magnitudes have a
    nonzero most significant word. Operations return independent
    results. Values are limited by addressable List capacity.
    """

    var _words: List[UInt32]
    var _negative: Bool

    def __init__(out self, value: Int = 0):
        """Construct from a signed machine integer in constant time."""
        self = Self.from_unsigned(_magnitude(Int64(value)))
        self._negative = value < 0

    def __init__(out self, *, var _words: List[UInt32], negative: Bool):
        _trim(_words)
        self._negative = negative and Bool(_words)
        self._words = _words^

    @staticmethod
    def from_unsigned(value: UInt64) -> Self:
        """Construct from all 64 bits, including the unsigned maximum."""
        var digits = List[UInt32]()
        if value:
            digits.append(UInt32(value))
            if value >> 32:
                digits.append(UInt32(value >> 32))
        return Self(_words=digits^, negative=False)

    def _unsigned(self) -> UInt64:
        # Requires a magnitude of at most two words.
        var n = UInt64(0)
        for i in range(len(self._words) - 1, -1, -1):
            n = (n << 32) | UInt64(self._words[i])
        return n

    def to_int(self) raises BigIntError -> Int:
        """Narrow exactly in O(1), raising out_of_range on overflow."""
        if len(self._words) > 2:
            raise BigIntError.out_of_range
        var n = self._unsigned()
        if n > UInt64(Int.max) + UInt64(self._negative):
            raise BigIntError.out_of_range
        return Int(UInt64(0) - n) if self._negative else Int(n)

    def __bool__(self) -> Bool:
        """Test for a nonzero value in O(1)."""
        return Bool(self._words)

    def sign(self) -> Int:
        """Return -1, 0 or 1 in O(1)."""
        return -1 if self._negative else Int(Bool(self))

    def bit_length(self) -> Int:
        """Count significant magnitude bits in O(1). Zero has length zero."""
        if not self:
            return 0
        var n = len(self._words)
        return 32 * n - Int(count_leading_zeros(self._words[n - 1]))

    def __eq__(self, other: Self) -> Bool:
        """Compare normalized values in linear time or less."""
        return self._negative == other._negative and self._words == other._words

    def __lt__(self, other: Self) -> Bool:
        """Compare signs and magnitudes in linear time or less."""
        if self._negative != other._negative:
            return self._negative
        var cmp = _compare_words(self._words, other._words)
        return cmp > 0 if self._negative else cmp < 0

    def __hash__(self, mut hasher: Some[Hasher]):
        """Hash sign, size and all words in linear time."""
        self._negative.__hash__(hasher)
        len(self._words).__hash__(hasher)
        for word in self._words:
            word.__hash__(hasher)

    def magnitude(self) -> Self:
        """Return the absolute value in linear time and space."""
        return Self(_words=self._words.copy(), negative=False)

    def __neg__(self) -> Self:
        """Return the additive inverse in linear time and space."""
        return Self(_words=self._words.copy(), negative=not self._negative)

    def _combine(self, other: Self, negative: Bool) -> Self:
        if self._negative == negative:
            if len(self._words) >= len(other._words):
                return Self(
                    _words=_sum_words(self._words, other._words),
                    negative=negative,
                )
            return Self(
                _words=_sum_words(other._words, self._words), negative=negative
            )
        var cmp = _compare_words(self._words, other._words)
        if cmp == 0:
            return Self()
        if cmp > 0:
            return Self(
                _words=_difference_words(self._words, other._words),
                negative=self._negative,
            )
        return Self(
            _words=_difference_words(other._words, self._words),
            negative=negative,
        )

    def __add__(self, other: Self) -> Self:
        """Add exactly in linear time and space."""
        return self._combine(other, other._negative)

    def __sub__(self, other: Self) -> Self:
        """Subtract exactly in linear time and space."""
        return self._combine(other, not other._negative)

    def __mul__(self, other: Self) -> Self:
        """Multiply m by n words in O(1+mn) time and O(m+n) storage."""
        var negative = self._negative != other._negative
        if len(self._words) <= len(other._words):
            return Self(
                _words=_product_words(self._words, other._words),
                negative=negative,
            )
        return Self(
            _words=_product_words(other._words, self._words), negative=negative
        )

    @staticmethod
    def parse(text: StringSpan, base: Int = 10) raises BigIntError -> Self:
        """Parse one complete ASCII integer in radix 2...36.

        Accept an optional plus or minus then one or more digits in
        either case. Check the radix first. O(d²) worst-case work and
        O(d) space for d input bytes. The input is never retained.
        """
        if not 2 <= base <= 36:
            raise BigIntError.invalid_base
        var bytes = text.as_bytes()
        var i = 0
        var negative = False
        if bytes and (bytes[0] == 43 or bytes[0] == 45):
            negative = bytes[0] == 45
            i = 1
        if i == len(bytes):
            raise BigIntError.invalid_syntax
        if base == 10 and len(bytes) - i > 19:
            return Self(_words=_parse_decimal(bytes[i:]), negative=negative)
        if base == 10:
            var small = UInt64(0)
            for k in range(i, len(bytes)):
                if not 48 <= bytes[k] <= 57:
                    raise BigIntError.invalid_syntax
                small = small * 10 + UInt64(bytes[k] - 48)
            var x = Self.from_unsigned(small)
            x._negative = negative and small != 0
            return x^
        var bits = _radix_bits(base)
        if bits:
            return Self(
                _words=_parse_aligned(bytes[i:], base, bits), negative=negative
            )
        var width, power = _group_size(base)
        var stop = i + 1 + (len(bytes) - i - 1) % width
        var words = List[UInt32]()
        while i < len(bytes):
            var group = UInt32(0)
            while i < stop:
                var d = _digit_value(bytes[i])
                if d >= base:
                    raise BigIntError.invalid_syntax
                group = group * UInt32(base) + UInt32(d)
                i += 1
            _multiply_add_word(words, power, group)
            stop += width
        return Self(_words=words^, negative=negative)

    def _decimal(self) -> String:
        # Accumulate high to low in groups of nineteen decimal digits.
        # The next carry is < 2^64 since each group is < 10^19.
        var paired = _pair_words(self._words)
        var groups = List[UInt64](capacity=2 * len(paired))
        for i in range(len(paired) - 1, -1, -1):
            var carry = UInt128(paired[i])
            for j in range(len(groups)):
                var x = (UInt128(groups[j]) << 64) | carry
                groups[j] = UInt64(x % UInt128(10000000000000000000))
                carry = x // UInt128(10000000000000000000)
            if carry:
                groups.append(UInt64(carry % UInt128(10000000000000000000)))
                if carry >= UInt128(10000000000000000000):
                    groups.append(
                        UInt64(carry // UInt128(10000000000000000000))
                    )
        var bytes = List[UInt8](capacity=19 * len(groups) + 1)
        for i in range(len(groups)):
            var x = groups[i]
            for _ in range(19):
                bytes.append(UInt8(x % 10) + 48)
                x //= 10
                if x == 0 and i == len(groups) - 1:
                    break
        if self._negative:
            bytes.append(45)
        bytes.reverse()
        # SAFETY: only decimal digits and an optional minus sign occur.
        return String(unsafe_from_utf8=Span(bytes))

    def _aligned(self, bits: Int) -> String:
        var chars = StringSpan("0123456789abcdefghijklmnopqrstuv").as_bytes()
        var n = 1 + (self.bit_length() - 1) // bits
        var bytes = List[UInt8](length=n + Int(self._negative), fill=45)
        var carry = UInt64(0)
        var used = 0
        var cursor = len(self._words)
        var mask = (UInt64(1) << UInt64(bits)) - 1
        # Work low to high. Only the leading group may be partial.
        var i = 0
        for j in range(len(bytes) - 1, Int(self._negative) - 1, -1):
            if used < bits and i < cursor:
                carry |= UInt64(self._words[i]) << UInt64(used)
                used += 32
                i += 1
            bytes[j] = chars[Int(carry & mask)]
            carry >>= UInt64(bits)
            used -= bits
        # SAFETY: ASCII alphabet, with a minus in the untouched prefix.
        return String(unsafe_from_utf8=Span(bytes))

    def _format(self, base: Int) -> String:
        if not self:
            return "0"
        if base == 10:
            if len(self._words) <= 2:
                return String(self)
            return self._decimal()
        var bits = _radix_bits(base)
        if bits:
            return self._aligned(bits)
        var width, power = _group_size(base)
        return self._render(base, width, power)

    def _render(self, base: Int, width: Int, power: UInt32) -> String:
        var digits = StringSpan(
            "0123456789abcdefghijklmnopqrstuvwxyz"
        ).as_bytes()
        var words = self._words.copy()
        var output = List[UInt8](capacity=width * len(words) * 2 + 1)
        while words:
            var piece = _divide_word(words, power)
            for _ in range(width):
                output.append(digits[Int(piece % UInt32(base))])
                piece //= UInt32(base)
                if not words and piece == 0:
                    break
        if self._negative:
            output.append(45)
        output.reverse()
        # SAFETY: the alphabet and optional minus sign are ASCII.
        return String(unsafe_from_utf8=Span(output))

    def to_string(self, base: Int = 10) raises BigIntError -> String:
        """Render lowercase digits in radix 2...36, no prefix or padding.

        O(d²) worst-case time and O(d) space for d output bytes.
        """
        if not 2 <= base <= 36:
            raise BigIntError.invalid_base
        return self._format(base)

    def write_to(self, mut writer: Some[Writer]):
        """Write the canonical decimal spelling with the cost of to_string."""
        if len(self._words) <= 2:
            if self._negative:
                writer.write("-")
            writer.write(self._unsigned())
        else:
            writer.write(self._decimal())

    @staticmethod
    def from_magnitude(
        bytes: ImmSpan[UInt8, _],
        *,
        big_endian: Bool = True,
        negative: Bool = False,
    ) -> Self:
        """Read a magnitude and apply a separate sign in linear time and space.

        Accept high zero padding and empty input. Own all result storage.
        """
        var n = len(bytes)
        var words = List[UInt32](capacity=n // 4 + 1)
        for j in range(0, n, 4):
            var digit = UInt32(0)
            for k in range(min(n - j, 4)):
                var i = n - j - k - 1 if big_endian else j + k
                digit |= UInt32(bytes[i]) << UInt32(k * 8)
            words.append(digit)
        return Self(_words=words^, negative=negative)

    def magnitude_bytes(self, *, big_endian: Bool = True) -> List[UInt8]:
        """Export the magnitude in linear time and space. Zero is one byte."""
        if not self:
            return [UInt8(0)]
        var n = 1 + (self.bit_length() - 1) // 8
        var result = List[UInt8](length=n, fill=0)
        for j in range(n):
            var i = n - j - 1 if big_endian else j
            result[i] = UInt8(self._words[j // 4] >> UInt32((j % 4) * 8))
        return result^
