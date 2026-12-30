"""Owned signed integers with dynamically sized magnitudes."""
from std.hash import Hasher
from std.bit import count_leading_zeros
from std.collections import ImmSpan, Span
from .integer_factors import _magnitude
from ._big_division import (
    _add_words,
    _left_words,
    _right_words,
    _binary_words,
    _divide_words,
)
from ._big_words import (
    _pair_words,
    _unpair_words,
    _trim,
    _compare_words,
    _sum_words,
    _difference_words,
    _multiply_add_word,
    _divide_word,
)
from ._big_gcd import _gcd_words
from ._big_product import _power_words, _product_words


def _parse_words(base: Int) -> Int:
    # Word groups per directly parsed block. Longer text is halved. The
    # decimal loops handle two words at once, so they pay off for longer.
    return 512 if base == 10 else 256


def _render_words(base: Int) -> Int:
    # Longest directly rendered magnitude in words.
    return 512 if base == 10 else 64


enum BigIntError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid text, unsupported arithmetic or a result outside the target."""

    case invalid_base
    case invalid_syntax
    case out_of_range
    case division_by_zero
    case invalid_shift
    case negative_radicand
    case negative_exponent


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


def _parse_general(
    bytes: ImmSpan[UInt8, _], base: Int
) raises BigIntError -> List[UInt32]:
    # Whole groups of digits that fit one word, high group first.
    var width, power = _group_size(base)
    var words = List[UInt32]()
    var i = 0
    var stop = 1 + (len(bytes) - 1) % width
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
    return words^


def _parse_digits(
    bytes: ImmSpan[UInt8, _], base: Int
) raises BigIntError -> List[UInt32]:
    # Read short blocks directly, then join neighbors level by level.
    # Every block except the highest spans the same number of digits.
    var group, factor = _group_size(base)
    var count = _parse_words(base)
    var pieces = List[List[UInt32]]()
    var end = len(bytes)
    while end > 0:
        var start = max(0, end - count * group)
        var block = bytes[start:end]
        pieces.append(
            _parse_decimal(block) if base == 10 else _parse_general(block, base)
        )
        end = start
    var power = List[UInt32]()
    if len(pieces) > 1:
        power = _power_words([factor], count)
    while len(pieces) > 1:
        var joined = List[List[UInt32]](capacity=(len(pieces) + 1) // 2)
        for i in range(0, len(pieces) - 1, 2):
            joined.append(
                _add_words(_product_words(pieces[i + 1], power), pieces[i])
            )
        if len(pieces) % 2:
            joined.append(pieces.pop())
        pieces = joined^
        if len(pieces) > 1:
            power = _product_words(power, power)
    return pieces.pop()


def _reverse_decimal(mut output: List[UInt8], words: List[UInt32]):
    # Accumulate high to low in groups of nineteen decimal digits.
    # The next carry is < 2^64 since each group is < 10^19.
    var paired = _pair_words(words)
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
                groups.append(UInt64(carry // UInt128(10000000000000000000)))
    for i in range(len(groups)):
        var x = groups[i]
        for _ in range(19):
            output.append(UInt8(x % 10) + 48)
            x //= 10
            if x == 0 and i == len(groups) - 1:
                break


def _reverse_general(
    mut output: List[UInt8], var words: List[UInt32], base: Int
):
    var digits = StringSpan("0123456789abcdefghijklmnopqrstuvwxyz").as_bytes()
    var width, power = _group_size(base)
    while words:
        var piece = _divide_word(words, power)
        for _ in range(width):
            output.append(digits[Int(piece % UInt32(base))])
            piece //= UInt32(base)
            if not words and piece == 0:
                break


def _reverse_digits(
    mut output: List[UInt8],
    var words: List[UInt32],
    base: Int,
    powers: List[List[UInt32]],
    level: Int,
    width: Int,
):
    # Append digits low first, with zeros up to the given width. Require
    # words < powers[level]^2, where powers[k] = powers[0]^(2^k).
    if level < 0 or len(words) <= _render_words(base):
        var end = len(output) + width
        if base == 10:
            _reverse_decimal(output, words)
        else:
            _reverse_general(output, words^, base)
        while len(output) < end:
            output.append(48)
        return
    var high, low = _divide_words(words, powers[level])
    if not high and not width:
        _reverse_digits(output, low^, base, powers, level - 1, 0)
        return
    var group, _ = _group_size(base)
    var split = (_render_words(base) * group) << level
    _reverse_digits(output, low^, base, powers, level - 1, split)
    _reverse_digits(
        output, high^, base, powers, level - 1, max(0, width - split)
    )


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
        """Multiply m by n words, m <= n, in O(m+n) storage.

        Worst case O(1+mn) for short factors, O(n m^0.585) by Karatsuba
        and O(n log m) by a modular transform once m reaches a few
        thousand words. Past 2^31 words in total, Karatsuba splits down
        to the transform. Squaring takes about two thirds of the time.
        """
        return Self(
            _words=_product_words(self._words, other._words),
            negative=self._negative != other._negative,
        )

    def gcd(self, other: Self) -> Self:
        """Return the nonnegative greatest common divisor.

        Zero is the identity, so two zeros give zero. For m <= n words use
        O(1+n+mn) time while m < 400 and then O(n/m M(m) log m) by recursive
        half-gcds, where M is the product time. Storage is linear. See
        CLRS 31.2 for Euclid's algorithm.
        """
        return Self(
            _words=_gcd_words(self._words, other._words), negative=False
        )

    def pow(self, exponent: Int) raises BigIntError -> Self:
        """Raise to a nonnegative power by repeated squaring.

        Zero to the zero is one. Reject negative exponents and results
        whose bit length could exceed Int.max. The cost is O(log exponent)
        products, dominated by those of the result's size, and storage is
        linear in the result, which must fit in available memory.
        """
        if exponent < 0:
            raise BigIntError.negative_exponent
        var bits = self.bit_length()
        # A magnitude of one or zero never grows.
        if bits > 1 and exponent > Int.max // bits:
            raise BigIntError.out_of_range
        if bits <= 1 and exponent:
            return Self(
                _words=self._words.copy(),
                negative=self._negative and exponent % 2 == 1,
            )
        return Self(
            _words=_power_words(self._words, exponent),
            negative=self._negative and exponent % 2 == 1,
        )

    def __pow__(self, exponent: Int) raises BigIntError -> Self:
        """Raise to a nonnegative power. See pow."""
        return self.pow(exponent)

    def div_rem(self, divisor: Self) raises BigIntError -> Tuple[Self, Self]:
        """Return quotient rounded toward zero and remainder.

        A nonzero remainder has the dividend's sign and magnitude
        below the divisor's. Reject division by zero. For n divisor and
        k quotient words use O(1+nk) worst-case time while either is
        short. Then recursive division takes O(max(n,k)/s M(s) log s)
        for s = min(n,k), where M(s) is the cost to multiply s words.
        Storage is linear. Both outputs are independent.
        """
        if not divisor:
            raise BigIntError.division_by_zero
        var q, r = _divide_words(self._words, divisor._words)
        return Self(
            _words=q^, negative=self._negative != divisor._negative
        ), Self(_words=r^, negative=self._negative)

    def floor_div_rem(
        self, divisor: Self
    ) raises BigIntError -> Tuple[Self, Self]:
        """Return the floor quotient and remainder with the divisor's sign.

        Same errors and asymptotic costs as div_rem.
        """
        var q, r = self.div_rem(divisor)
        if r and self._negative != divisor._negative:
            return q - Self(1), r + divisor
        return q^, r^

    def __floordiv__(self, divisor: Self) raises BigIntError -> Self:
        """Divide toward negative infinity. See floor_div_rem."""
        var q, _ = self.floor_div_rem(divisor)
        return q^

    def __mod__(self, divisor: Self) raises BigIntError -> Self:
        """Return the floor remainder. See floor_div_rem."""
        var _, r = self.floor_div_rem(divisor)
        return r^

    def __lshift__(self, count: Int) raises BigIntError -> Self:
        """Multiply by 2^count in time and space linear in output size.

        Reject negative counts or overflow in the bit length. Storage
        must fit in available memory. Zero needs no added storage.
        """
        if count < 0:
            raise BigIntError.invalid_shift
        if self and count > Int.max - self.bit_length():
            raise BigIntError.out_of_range
        return Self(
            _words=_left_words(self._words, count), negative=self._negative
        )

    def __rshift__(self, count: Int) raises BigIntError -> Self:
        """Divide by 2^count toward negative infinity in linear time and space.

        Reject negative counts. Beyond the magnitude return -1 or zero.
        """
        if count < 0:
            raise BigIntError.invalid_shift
        return Self(
            _words=_right_words(self._words, count, self._negative),
            negative=self._negative,
        )

    def _binary[op: Int](self, other: Self) -> Self:
        var words, negative = _binary_words[op](
            self._words, self._negative, other._words, other._negative
        )
        return Self(_words=words^, negative=negative)

    def __and__(self, other: Self) -> Self:
        """Sign-extended bitwise intersection in linear time and space."""
        return self._binary[0](other)

    def __or__(self, other: Self) -> Self:
        """Sign-extended bitwise union in linear time and space."""
        return self._binary[1](other)

    def __xor__(self, other: Self) -> Self:
        """Sign-extended exclusive or in linear time and space."""
        return self._binary[2](other)

    def __invert__(self) -> Self:
        """Flip every bit including the sign extension. O(n) time and space."""
        return Self(-1) - self

    def _small_root(self) -> Tuple[Self, Self]:
        # At most four 32-bit words. Newton's initial upper bound
        # and the sum of each pair both fit in 128 bits.
        var x = UInt128(0)
        for i in range(len(self._words) - 1, -1, -1):
            x = (x << 32) | UInt128(self._words[i])
        if x == 0:
            return Self(), Self()
        var root = UInt128(1) << UInt128((self.bit_length() + 1) // 2)
        while True:
            var better = (root + x // root) >> 1
            if better >= root:
                break
            root = better
        var remainder = x - root * root
        var tail = List[UInt32](capacity=3)
        while remainder:
            tail.append(UInt32(remainder))
            remainder >>= 32
        return Self.from_unsigned(UInt64(root)), Self(
            _words=tail^, negative=False
        )

    def _join_block(self, upper: Self, start: Int, length: Int) -> Self:
        # Concatenate a nonnegative upper value and a block of digits
        # from this magnitude, retaining all internal zero words.
        var words = List[UInt32](capacity=len(upper._words) + length)
        for i in range(start, start + length):
            words.append(self._words[i])
        words.extend(Span(upper._words))
        return Self(_words=words^, negative=False)

    def sqrt_rem(self) raises BigIntError -> Tuple[Self, Self]:
        """Return the floor square root r and residual self-r*r.

        Reject negative input. For n words the cost is that of dividing
        n by n/2 words, O(M(n) log n) for multiplication cost M, with
        linear storage. The residual is at most 2r.
        """
        if self._negative:
            raise BigIntError.negative_radicand
        if len(self._words) <= 4:
            return self._small_root()
        # Split x = A*B² + D*B + E where B = 2^(32*width).
        # For s=floor(sqrt(A)), this choice ensures 2*s >= B.
        var width = self.bit_length() // 128
        var upper = self >> (64 * width)
        var s, remainder = upper.sqrt_rem()
        var numerator = self._join_block(remainder, width, width)
        var q, v = numerator.div_rem(s + s)
        var root = (s << (32 * width)) + q
        var residual = self._join_block(v, 0, width) - q * q
        # 0 <= q <= B and 0 <= v < 2s. The only possible error
        # is an overestimate by one. Adjust the square exactly.
        if residual._negative:
            residual = residual + root + root - Self(1)
            root = root - Self(1)
        return root^, residual^

    @staticmethod
    def parse(text: StringSpan, base: Int = 10) raises BigIntError -> Self:
        """Parse one complete ASCII integer in radix 2...36.

        Accept an optional plus or minus then one or more digits in
        either case. Check the radix first. For d input bytes use O(d)
        space, O(d) work in power-of-two radices and otherwise
        O(M(d) log d) for multiplication cost M. Never retain the input.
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
        if base == 10 and len(bytes) - i <= 19:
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
        return Self(_words=_parse_digits(bytes[i:], base), negative=negative)

    def _digits(self, base: Int) -> String:
        # Square the power until it exceeds the root of the magnitude.
        var group, factor = _group_size(base)
        var powers = List[List[UInt32]]()
        if len(self._words) > _render_words(base):
            powers.append(_power_words([factor], _render_words(base)))
            while 2 * len(powers[len(powers) - 1]) - 1 <= len(self._words):
                ref last = powers[len(powers) - 1]
                var next = _product_words(last, last)
                powers.append(next^)
        var output = List[UInt8](capacity=2 * group * len(self._words) + 1)
        _reverse_digits(
            output, self._words.copy(), base, powers, len(powers) - 1, 0
        )
        if self._negative:
            output.append(45)
        output.reverse()
        # SAFETY: the alphabet and optional minus sign are ASCII.
        return String(unsafe_from_utf8=Span(output))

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
        if base == 10 and len(self._words) <= 2:
            return String(self)
        var bits = _radix_bits(base)
        if bits:
            return self._aligned(bits)
        return self._digits(base)

    def to_string(self, base: Int = 10) raises BigIntError -> String:
        """Render lowercase digits in radix 2...36, no prefix or padding.

        For d output bytes use O(d) time in power-of-two radices, otherwise
        O(M(d) log d) for multiplication cost M, and O(d) space.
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
            writer.write(self._digits(10))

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
