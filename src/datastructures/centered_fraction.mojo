"""Exact nearest-integer continued fractions with bounded output."""

from std.collections import ImmSpan
from ._big_division import _divide_words
from ._big_words import (
    _compare_words,
    _difference_words,
    _multiply_add_word,
    _sum_words,
)
from .big_integer import BigInt
from .big_rational import BigRational


enum CenteredFractionError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid term cap, nonfinite argument or unavailable prefix."""

    case invalid_budget
    case nonfinite_input
    case invalid_prefix


struct CenteredContinuedFraction(Copyable, Movable, Sized):
    """Own signed BigInt partial quotients with ties away from zero.

    Every term after the first has magnitude at least two. The default
    cap suffices for every finite Float64. For k terms and input words
    bounded by W, construction takes O(k W^2) time, O(W) scratch and
    O(k W) result space. See docs/conditioning.md.
    """

    var _terms: List[BigInt]
    var _exact: Bool

    def __init__(
        out self, value: Float64, *, max_terms: Int = 1075
    ) raises CenteredFractionError:
        """Expand the exact finite value. Check the positive term cap first.

        Both zeros give a single zero. A short cap returns a prefix.
        Binary64 operands have bounded size, so work and storage are O(k).
        """
        if max_terms <= 0:
            raise CenteredFractionError.invalid_budget
        var fraction: BigRational
        try:
            fraction = BigRational.from_float64(value)
        except:
            raise CenteredFractionError.nonfinite_input
        self = Self(fraction, max_terms=max_terms)

    def __init__(
        out self, value: BigRational, *, max_terms: Int = 1075
    ) raises CenteredFractionError:
        """Expand a borrowed rational, retaining no references.

        Reject nonpositive max_terms. Stop at the cap or a zero
        remainder. Allocate only for the terms actually produced.
        """
        if max_terms <= 0:
            raise CenteredFractionError.invalid_budget
        var a = value.numerator()._words.copy()
        var b = value.denominator()._words.copy()
        var negative = value.sign() < 0
        self._terms = List[BigInt]()
        while b and len(self._terms) < max_terms:
            var q, r = _divide_words(a, b)
            # Round the magnitude up on ties. The remainder then
            # changes sign and its magnitude is b-r.
            var up = _compare_words(_sum_words(r, r), b) >= 0
            if up:
                _multiply_add_word(q, 1, 1)
                r = _difference_words(b, r)
            self._terms.append(BigInt(_words=q^, negative=negative))
            negative = negative != up
            a = b^
            b = r^
        self._exact = not b

    def __len__(self) -> Int:
        """Return the number of stored terms, always at least one, in O(1)."""
        return len(self._terms)

    def is_exact(self) -> Bool:
        """Return whether the remainder vanished by the last term in O(1)."""
        return self._exact

    def coefficients(self) -> ImmSpan[BigInt, origin_of(self._terms[0])]:
        """Borrow all terms in O(1), valid while this owner stays in place."""
        return self._terms[:]

    def _fold(self, terms: Int) -> BigRational:
        var p = BigInt(1)
        var q = BigInt()
        for i in range(terms - 1, -1, -1):
            var next = self._terms[i] * p + q
            q = p^
            p = next^
        # Each step preserves gcd(p,q) = 1. Only the denominator's
        # sign needs normalizing.
        if q.sign() < 0:
            return BigRational(_reduced=-p, _positive=-q)
        return BigRational(_reduced=p^, _positive=q^)

    def convergent(self) -> BigRational:
        """Return the owned reduced rational for all k available terms.

        With at most M words per partial numerator or denominator use
        O(k M^2) time and O(M) scratch plus the result.
        """
        return self._fold(len(self))

    def convergent(
        self, terms: Int
    ) raises CenteredFractionError -> BigRational:
        """Return a fresh exact convergent for 1 through len(self) terms.

        Reject other prefix lengths. As for convergent(), use O(k M^2)
        time and O(M) scratch for the selected k terms.
        """
        if terms <= 0 or terms > len(self):
            raise CenteredFractionError.invalid_prefix
        return self._fold(terms)
