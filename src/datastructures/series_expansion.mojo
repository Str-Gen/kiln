"""Exact bounded digit expansions for binary64 and rational inputs."""

from std.collections import ImmSpan
from ._big_division import _divide_words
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


struct EngelExpansion(Copyable, Movable, Sized):
    """Own positive, nondecreasing BigInt digits and a completion flag.

    The represented sum starts with 1/d[0] and adds the reciprocal
    of each successive cumulative product. See docs/alternative-quadrature.md.
    """

    var _digits: List[BigInt]
    var _exact: Bool

    def __init__(
        out self, value: Float64, *, max_terms: Int = 256
    ) raises ExpansionError:
        """Expand a positive finite value exactly up to the positive cap.

        Check the cap first. O(k) time and storage for k stored terms at
        fixed binary64 precision. A large integer can exhaust the cap.
        """
        self = Self(_finite_fraction(value, max_terms), max_terms=max_terms)

    def __init__(
        out self, value: BigRational, *, max_terms: Int = 256
    ) raises ExpansionError:
        """Expand a borrowed positive rational. Retain no references.

        Check the cap first. For up to W input words and k stored digits,
        use O(k W^2) time, O(W) scratch and O(k W) result space. Allocate
        for stored digits only. A short cap returns a partial expansion.
        """
        if max_terms <= 0:
            raise ExpansionError.invalid_budget
        if value.sign() <= 0:
            raise ExpansionError.nonpositive
        self._digits = List[BigInt]()
        var a = value.numerator()._words.copy()
        ref b = value.denominator()._words
        while a and len(self._digits) < max_terms:
            # Write b=q*a+r. If r is nonzero, d=q+1 gives the new
            # numerator d*a-b=a-r. Otherwise d=q ends the expansion.
            var q, r = _divide_words(b, a)
            if r:
                _multiply_add_word(q, 1, 1)
                r = _difference_words(a, r)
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

    def _fold(self, terms: Int) -> BigRational:
        var a = BigInt()
        var b = BigInt(1)
        for i in range(terms - 1, -1, -1):
            # Invert x' = d*x-1, deferring reduction to the end.
            a = a + b
            b = b * self._digits[i]
        var p, q = _cancel(a, b)
        return BigRational(_reduced=p^, _positive=q^)

    def prefix(self) -> BigRational:
        """Own the exact sum of all k stored terms, even after truncation.

        For up to M intermediate words use O(k M^2) work plus final
        reduction and O(M) scratch and result storage.
        """
        return self._fold(len(self))

    def prefix(self, terms: Int) raises ExpansionError -> BigRational:
        """Sum the first 1 through len(self) terms. Same costs as prefix()."""
        if terms <= 0 or terms > len(self):
            raise ExpansionError.invalid_prefix
        return self._fold(terms)
