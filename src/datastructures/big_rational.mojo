"""Canonical ratios of two owned arbitrary-precision integers."""
from std.hash import Hasher
from std.memory import bitcast
from std.bit import count_trailing_zeros
from .big_integer import BigInt
from ._big_division import _divide_words, _left_words
from ._big_words import _compare_words
from ._big_gcd import _gcd


enum BigRationalError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid finite rational construction or division."""

    case zero_denominator
    case division_by_zero
    case nonfinite


def _one(x: BigInt) -> Bool:
    return len(x._words) == 1 and x._words[0] == 1


def _exact(value: BigInt, factor: BigInt) -> BigInt:
    # Requires a positive factor known to divide value exactly.
    if _one(factor):
        return value.copy()
    var q, _ = _divide_words(value._words, factor._words)
    return BigInt(_words=q^, negative=value._negative)


def _cancel(a: BigInt, b: BigInt) -> Tuple[BigInt, BigInt]:
    if a._words == b._words:
        return BigInt(a.sign()), BigInt(b.sign())
    if _one(a) or _one(b):
        return a.copy(), b.copy()
    var g = _gcd(a, b)
    return _exact(a, g), _exact(b, g)


struct BigRational(Boolable, Comparable, Copyable, Hashable, Movable, Writable):
    """Signed exact fraction in lowest terms with positive denominator.

    Each result owns its components. Only zero has a zero numerator
    and it always has denominator one. Storage follows BigInt limits.
    See docs/big-rational.md for arithmetic and conversion costs.
    """

    var _num: BigInt
    var _den: BigInt

    def __init__(
        out self, numerator: Int = 0, denominator: Int = 1
    ) raises BigRationalError:
        """Reduce signed machine inputs, including Int.min."""
        self = Self(BigInt(numerator), BigInt(denominator))

    def __init__(
        out self, var numerator: BigInt, var denominator: BigInt
    ) raises BigRationalError:
        """Reduce and move components. Reject a zero denominator."""
        if not denominator:
            raise BigRationalError.zero_denominator
        if not numerator:
            self._num = BigInt()
            self._den = BigInt(1)
            return
        if denominator._negative:
            denominator._negative = False
            numerator._negative = not numerator._negative
        var n, d = _cancel(numerator, denominator)
        self._num = n^
        self._den = d^

    def __init__(out self, *, var _reduced: BigInt, var _positive: BigInt):
        self._num = _reduced^
        self._den = _positive^

    def numerator(self) -> ref[self._num] BigInt:
        """Borrow numerator storage. Replacement updates this same location."""
        return self._num

    def denominator(self) -> ref[self._den] BigInt:
        """Borrow the positive denominator with the same lifetime."""
        return self._den

    def sign(self) -> Int:
        """Return -1, 0 or 1."""
        return self._num.sign()

    def __bool__(self) -> Bool:
        """Test the numerator for a nonzero value."""
        return Bool(self._num)

    def __eq__(self, other: Self) -> Bool:
        """Compare normalized components without division."""
        return self._num == other._num and self._den == other._den

    def __lt__(self, other: Self) -> Bool:
        """Order by exact cross products."""
        return self._num * other._den < other._num * self._den

    def __hash__(self, mut hasher: Some[Hasher]):
        """Hash both normalized components."""
        self._num.__hash__(hasher)
        self._den.__hash__(hasher)

    def write_to(self, mut writer: Some[Writer]):
        """Write the numerator and omit a denominator of one."""
        writer.write(self._num)
        if not _one(self._den):
            writer.write("/", self._den)

    def __neg__(self) -> Self:
        """Return the additive inverse."""
        return Self(_reduced=-self._num, _positive=self._den.copy())

    def _combine(self, other: Self, subtract: Bool) -> Self:
        # b = g*u and d = g*v with gcd(u,v)=1. Only g can
        # share a factor with a*v +/- c*u after adding a/b and c/d.
        if self._den == other._den:
            var num = (
                self._num - other._num if subtract else self._num + other._num
            )
            if not num:
                return Self(_reduced=BigInt(), _positive=BigInt(1))
            var top, bottom = _cancel(num, self._den)
            return Self(_reduced=top^, _positive=bottom^)
        var g = _gcd(self._den, other._den)
        var u = _exact(self._den, g)
        var v = _exact(other._den, g)
        var left = self._num * v
        var right = other._num * u
        var n = left - right if subtract else left + right
        if not n:
            return Self(_reduced=BigInt(), _positive=BigInt(1))
        if _one(g):
            return Self(_reduced=n^, _positive=u * v)
        var h = _gcd(n, g)
        return Self(_reduced=_exact(n, h), _positive=u * _exact(other._den, h))

    def __add__(self, other: Self) -> Self:
        """Compute the sum using the common denominator factors."""
        return self._combine(other, False)

    def __sub__(self, other: Self) -> Self:
        """Subtract, reducing the result even after nearly complete cancellation.
        """
        return self._combine(other, True)

    def __mul__(self, other: Self) -> Self:
        """Cancel each numerator against the opposite denominator first."""
        if not self or not other:
            return Self(_reduced=BigInt(), _positive=BigInt(1))
        var a, d = _cancel(self._num, other._den)
        var c, b = _cancel(other._num, self._den)
        return Self(_reduced=a * c, _positive=b * d)

    def reciprocal(self) raises BigRationalError -> Self:
        """Invert a nonzero rational, preserving the denominator sign rule."""
        if not self:
            raise BigRationalError.division_by_zero
        var num = self._den.copy()
        num._negative = self._num._negative
        return Self(_reduced=num^, _positive=self._num.magnitude())

    def __truediv__(self, other: Self) raises BigRationalError -> Self:
        """Divide exactly after rejecting a zero divisor."""
        return self * other.reciprocal()

    @staticmethod
    def from_float64(value: Float64) raises BigRationalError -> Self:
        """Recover the exact finite binary64 value. Both zeros yield 0/1."""
        var bits = bitcast[.uint64](value)
        var field = Int((bits >> 52) & 2047)
        if field == 2047:
            raise BigRationalError.nonfinite
        var digits = bits & 0x000FFFFFFFFFFFFF
        var power = max(field, 1) - 1075
        if field:
            digits |= UInt64(1) << 52
        if not digits:
            return Self(_reduced=BigInt(), _positive=BigInt(1))
        var zeros = count_trailing_zeros(digits)
        digits >>= zeros
        power += Int(zeros)
        var num = BigInt.from_unsigned(digits)
        var den = BigInt(1)
        if power > 0:
            num._words = _left_words(num._words, power)
        elif power < 0:
            den._words = _left_words(den._words, -power)
        num._negative = Bool(bits >> 63)
        return Self(_reduced=num^, _positive=den^)

    def to_float64(self) -> Float64:
        """Round once to nearest, ties even. Preserve the sign on underflow.

        Overflow yields signed infinity. Scale by no more than 1074
        bits and round a single integer quotient with its exact residual.
        """
        return _ratio_to_float64(self._num, self._den)


def _ratio_to_float64(
    numerator: BigInt, denominator: BigInt, power: Int = 0
) -> Float64:
    # Scale the quotient by 2^power before rounding. Internal exponents
    # are bounded so adding either bit length remains representable.
    # Requires a positive denominator. Rounding needs no GCD reduction.
    if not numerator:
        return 0
    # Exactly representable operands below 2^53 need just one
    # binary64 division, far from the subnormal boundary.
    if (
        power == 0
        and numerator.bit_length() <= 53
        and denominator.bit_length() <= 53
    ):
        var x = Float64(numerator._unsigned()) / Float64(
            denominator._unsigned()
        )
        return -x if numerator._negative else x
    var sign_bit = UInt64(numerator._negative) << 63
    var diff = numerator.bit_length() - denominator.bit_length() + power
    if diff > 1024:
        return bitcast[.float64](sign_bit | 0x7FF0000000000000)
    if diff < -1075:
        return bitcast[.float64](sign_bit)
    # Keep a guard bit if available. On the subnormal grid,
    # one unit is already 2^-1074 and must be rounded only once.
    var shift = min(1074, 53 - diff)
    var align = shift + power
    var raw: UInt64
    if align > 0:
        raw = _round_bits(
            _left_words(numerator._words, align), denominator._words, shift
        )
    else:
        raw = _round_bits(
            numerator._words, _left_words(denominator._words, -align), shift
        )
    return bitcast[.float64](sign_bit | raw)


def _sqrt_ratio_to_float64(a: BigInt, b: BigInt, power: Int) -> Float64:
    # Round sqrt(a/b)*2^power directly. Require a>=0, b>0 and bounded
    # exponents. The floor log2 of the root is e or e-1.
    if not a:
        return 0
    var e = (a.bit_length() - b.bit_length()) // 2 + power
    if e > 1024:
        return bitcast[.float64](UInt64(0x7FF0000000000000))
    if e < -1075:
        return 0
    var shift = min(1074, 53 - e)
    # Keep one extra binary digit even on the subnormal grid. Taking
    # the integer square root of the floor preserves the integer part.
    var align = 2 * (shift + power + 1)
    var quotient: List[UInt32]
    var rest: List[UInt32]
    if align > 0:
        quotient, rest = _divide_words(_left_words(a._words, align), b._words)
    else:
        quotient, rest = _divide_words(a._words, _left_words(b._words, -align))
    # The scaled root is below 2^55, so its square fits four words.
    var root, tail = BigInt(_words=quotient^, negative=False)._small_root()
    var digits = root._unsigned()
    var sticky = Bool(tail) or Bool(rest)
    if digits >= UInt64(1) << 54:
        sticky = sticky or Bool(digits & 1)
        digits >>= 1
        shift -= 1
    if (digits & 1) and (sticky or (digits & 2)):
        digits += 1
    var bits = (UInt64(1074 - shift) << 52) + (digits >> 1)
    return bitcast[.float64](min(bits, UInt64(0x7FF0000000000000)))


enum _RatioRounding(Equatable, ImplicitlyCopyable):
    case nearest
    case upward
    case downward


def _round_bits[
    rounding: _RatioRounding = .nearest
](a: List[UInt32], b: List[UInt32], var shift: Int) -> UInt64:
    # Round a positive magnitude. Directed cuts preserve the order
    # of comparisons with binary64 coordinates at exact boundaries.
    var q, r = _divide_words(a, b)
    var digits = BigInt(_words=q^, negative=False)._unsigned()
    if digits >= UInt64(1) << 53:
        comptime if rounding == _RatioRounding.upward:
            var discarded = Bool(digits & 1) or Bool(r)
            digits = (digits >> 1) + UInt64(discarded)
        elif rounding == _RatioRounding.downward:
            digits >>= 1
        else:
            # Drop the guard bit. Any residual breaks a tie upward.
            if (digits & 1) and (r or (digits & 2)):
                digits += 1
            digits >>= 1
        shift -= 1
    else:
        comptime if rounding == _RatioRounding.upward:
            digits += UInt64(Bool(r))
        elif rounding == _RatioRounding.nearest:
            var cmp = _compare_words(_left_words(r, 1), b)
            if cmp > 0 or (cmp == 0 and (digits & 1)):
                digits += 1
    # The leading bit contributes one exponent unit. A carry
    # automatically promotes a subnormal or increments the binade.
    var rounded = (UInt64(1074 - shift) << 52) + digits
    return min(rounded, UInt64(0x7FF0000000000000))
