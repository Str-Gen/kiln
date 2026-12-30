"""Exact bounded digit expansions for binary64 and rational inputs."""

from std.collections import ImmSpan
from ._big_division import _divide_words
from ._big_product import _product_words
from ._big_words import _difference_words, _multiply_add_word
from .big_integer import BigInt
from .big_rational import BigRational, _cancel


enum ExpansionError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid digit budget, argument or prefix length."""

    case invalid_budget
    case nonfinite_input
    case nonpositive
    case invalid_prefix


def _finite_fraction(
    value: Float64, cap: Int
) raises ExpansionError -> BigRational:
    if cap <= 0:
        raise ExpansionError.invalid_budget
    try:
        return BigRational.from_float64(value)
    except:
        raise ExpansionError.nonfinite_input


def _reduced(a: BigInt, b: BigInt) -> BigRational:
    var p, q = _cancel(a, b)
    return BigRational(_reduced=p^, _positive=q^)


struct _SeriesExpansion[luroth: Bool](Copyable, Movable, Sized):
    """Own exact BigInt digits and a completion flag.

    Engel has nondecreasing positive digits. Lüroth starts with the
    floor and then has positive fractional digits. The aliases choose
    one rule at compile time. See docs/alternative-quadrature.md.
    """

    var _digits: List[BigInt]
    var _exact: Bool

    def __init__(
        out self, value: Float64, *, max_terms: Int = 256
    ) raises ExpansionError:
        """Expand a finite value up to the positive cap. Engel requires x > 0.

        Check the cap first. O(k) time and storage for k stored terms at
        fixed binary64 precision. Either expansion can exhaust the cap.
        """
        self = Self(_finite_fraction(value, max_terms), max_terms=max_terms)

    def __init__(
        out self, value: BigRational, *, max_terms: Int = 256
    ) raises ExpansionError:
        """Borrow a rational, positive for Engel. Retain no references.

        Check the cap first. For up to W input words and k stored digits,
        use O(k W^2) time, O(W) scratch and O(k W) result space. Allocate
        for stored digits only. A short cap returns a partial expansion.
        """
        if max_terms <= 0:
            raise ExpansionError.invalid_budget
        comptime if not Self.luroth:
            if value.sign() <= 0:
                raise ExpansionError.nonpositive
        self._digits = List[BigInt]()
        var a = value.numerator()._words.copy()
        ref b = value.denominator()._words
        comptime if Self.luroth:
            # Floor the signed input. Leave a nonnegative proper fraction.
            var negative = value.sign() < 0
            var integer, rest = _divide_words(a, b)
            if negative and rest:
                _multiply_add_word(integer, 1, 1)
                rest = _difference_words(b, rest)
            self._digits.append(BigInt(_words=integer^, negative=negative))
            a = rest^
        if len(a) <= 2 and len(b) <= 2:
            # Stay in machine words throughout. For Engel, a-r < a.
            # For Lüroth, q*(a-r) <= q*a <= b. A nonzero remainder
            # implies q < b, so the upward adjustment fits as well.
            var num = BigInt(_words=a^, negative=False)._unsigned()
            var den = value.denominator()._unsigned()
            while num and len(self._digits) < max_terms:
                var digit = den // num
                var rem = den % num
                comptime if Self.luroth:
                    num = digit * (num - rem) if rem else 0
                    digit -= UInt64(not rem)
                else:
                    num = num - rem if rem else 0
                    digit += UInt64(Bool(rem))
                self._digits.append(BigInt.from_unsigned(digit))
            self._exact = not num
            return
        while a and len(self._digits) < max_terms:
            # Write b=q*a+r. Engel takes ceil(b/a). Lüroth takes
            # ceil(b/a)-1. Either terminates at the first exact quotient.
            var q, r = _divide_words(b, a)
            if r:
                r = _difference_words(a, r)
                comptime if Self.luroth:
                    r = _product_words(q, r)
                else:
                    _multiply_add_word(q, 1, 1)
            else:
                comptime if Self.luroth:
                    q = _difference_words(q, [UInt32(1)])
            self._digits.append(BigInt(_words=q^, negative=False))
            a = r^
        self._exact = not a

    def __len__(self) -> Int:
        """Return the number of stored digits, at least one, in O(1)."""
        return len(self._digits)

    def is_exact(self) -> Bool:
        """In O(1), report whether the last digit gave a zero remainder."""
        return self._exact

    def digits(self) -> ImmSpan[BigInt, origin_of(self._digits[0])]:
        """Borrow all digits in O(1), valid while the owner remains in place."""
        return self._digits[:]

    def _fold(self, terms: Int) -> Tuple[BigInt, BigInt]:
        # Fold the longest suffix that fits two UInt64s. Form one
        # product at a time in UInt128 and widen before losing a bit.
        var stop = Int(Self.luroth)
        var end = terms
        var p = UInt64(0)
        var q = UInt64(1)
        while end > stop:
            ref digit = self._digits[end - 1]
            if len(digit._words) > 2:
                break
            var d = UInt128(digit._unsigned())
            var scaled = UInt128(q) * d
            if scaled > UInt128(UInt64.max):
                break
            var next_p = UInt128(p)
            var next_q = scaled
            comptime if Self.luroth:
                next_p += scaled
                next_q *= d + 1
            else:
                next_p += UInt128(q)
            if (next_p | next_q) > UInt128(UInt64.max):
                break
            p = UInt64(next_p)
            q = UInt64(next_q)
            end -= 1
        var a = BigInt.from_unsigned(p)
        var b = BigInt.from_unsigned(q)
        # Defer reduction so consecutive Lüroth endpoints differ
        # by exactly one unit of the unreduced denominator.
        for i in range(end - 1, stop - 1, -1):
            ref d = self._digits[i]
            comptime if Self.luroth:
                var scaled = b * d
                a = a + scaled
                b = scaled * (d + BigInt(1))
            else:
                a = a + b
                b = b * d
        comptime if Self.luroth:
            a = a + self._digits[0] * b
        return a^, b^

    def prefix(self) -> BigRational:
        """Own the exact sum of all k stored terms, even after truncation.

        For up to M intermediate words use O(k M^2) work plus final
        reduction and O(M) scratch and result storage.
        """
        var a, b = self._fold(len(self))
        return _reduced(a, b)

    def prefix(self, terms: Int) raises ExpansionError -> BigRational:
        """Sum the first 1 through len(self) terms. Same costs as prefix()."""
        if terms <= 0 or terms > len(self):
            raise ExpansionError.invalid_prefix
        var a, b = self._fold(terms)
        return _reduced(a, b)

    def cylinder(
        self, terms: Int
    ) raises ExpansionError -> Tuple[
        BigRational, BigRational
    ] where Self.luroth:
        """Return the exact [lo,hi) sharing the first terms Lüroth digits.

        Require 1 through len(self) terms. Own both endpoints. Use the
        same work and space as prefix(terms), with two final reductions.
        """
        if terms <= 0 or terms > len(self):
            raise ExpansionError.invalid_prefix
        var a, b = self._fold(terms)
        return _reduced(a, b), _reduced(a + BigInt(1), b)


comptime EngelExpansion = _SeriesExpansion[False]
comptime LurothExpansion = _SeriesExpansion[True]
