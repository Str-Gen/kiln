"""Outward-rounded closed sets of finite real numbers. See docs/real-intervals.md."""

from std.collections import ImmSpan
from std.sys import simd_width_of
from std.math import abs, inf, isfinite, nextafter, sqrt
from ._compensated import _compensated_add
from ._exact_products import _Factor, _Unsigned


def _infinity() -> Float64:
    return inf[.float64]()


def _direct[up: Bool](r: Float64, delta: Float64) -> Float64:
    # delta has the sign of the exact result minus the rounded one.
    if delta > 0 if up else delta < 0:
        return nextafter(r, _infinity() if up else -_infinity())
    return r


def _overflow[up: Bool](r: Float64) -> Float64:
    if (r > 0) == up:
        return r
    return -Float64.max_finite if up else Float64.max_finite


def _sum[up: Bool](a: Float64, b: Float64) -> Float64:
    var (s, e) = _compensated_add[1](a, 0, b)
    if not isfinite(s):
        if isfinite(a) and isfinite(b):
            return _overflow[up](s)
        return s
    # FastTwoSum, ordering by magnitude. With gradual underflow
    # the rounding error in a sum is itself representable.
    return _direct[up](s, e)


def _small_product(a: Float64, b: Float64, c: Float64) -> Float64:
    # Sign of a*b-c, for finite values when a*b and c have the
    # same sign or one of them is zero. Compare exact significands.
    if a == 0 or b == 0:
        return -c
    var x = _Factor(a)
    var y = _Factor(b)
    var sign = Float64(x.sign * y.sign)
    if c == 0:
        return sign
    var z = _Factor(c)
    var shift = z.shift + 1074 - x.shift - y.shift
    if shift >= 106:
        return -sign
    if shift <= -53:
        return sign
    var lhs = _Unsigned(x.mantissa) * _Unsigned(y.mantissa)
    var rhs = _Unsigned(z.mantissa)
    if shift >= 0:
        rhs <<= _Unsigned(shift)
    else:
        lhs <<= _Unsigned(-shift)
    if lhs == rhs:
        return 0
    return sign if lhs > rhs else -sign


def _residual(a: Float64, b: Float64, c: Float64) -> Float64:
    var e = a.fma(b, -c)
    # A product has at most 106 significand bits. Near zero its
    # difference from a rounded value can underflow even in an FMA.
    if e == 0 and abs(c) < 1e-289:
        return _small_product(a, b, c)
    return e


def _mul[up: Bool](a: Float64, b: Float64) -> Float64:
    if a == 0 or b == 0:
        return 0
    var r = a * b
    if not isfinite(r):
        if isfinite(a) and isfinite(b):
            return _overflow[up](r)
        return r
    return _direct[up](r, _residual(a, b, r))


def _divide[up: Bool](a: Float64, b: Float64) -> Float64:
    # b >= 0. Only nonzero numerators meet the open limit at b=0.
    if b == 0:
        return _infinity() if a > 0 else -_infinity()
    if not isfinite(b):
        return 0
    var r = a / b
    if not isfinite(r):
        if isfinite(a):
            return _overflow[up](r)
        return r
    return _direct[up](r, -_residual(r, b, a))


def _root[up: Bool](x: Float64) -> Float64:
    if x == 0 or not isfinite(x):
        return x
    var r = sqrt(x)
    return _direct[up](r, -_residual(r, r, x))


enum IntervalRelation(Equatable, ImplicitlyCopyable, Writable):
    """The pointwise relation to test on a pair of intervals."""

    case lt
    case le
    case eq
    case ne
    case ge
    case gt


struct RealInterval(Equatable, ImplicitlyCopyable):
    """A closed binary64 enclosure with infinities as open bounds at infinity.

    Own the two endpoints. Copies and operations use constant time and
    space. Reversed, NaN and singleton infinite inputs give the empty set.
    Use nearest-even arithmetic with gradual underflow and no reassociation.
    """

    var _lo: Float64
    var _hi: Float64

    def __init__(out self):
        """Construct the empty set."""
        self._lo = _infinity()
        self._hi = -_infinity()

    def __init__(out self, x: Float64):
        """Enclose the single finite point x."""
        self = Self(x, x)

    def __init__(out self, low: Float64, high: Float64):
        """Enclose the finite points between the bounds, inclusive."""
        if low <= high and low < _infinity() and high > -_infinity():
            self._lo = low
            self._hi = high
        else:
            self = Self()

    @staticmethod
    def whole() -> Self:
        """All finite real points."""
        return Self(-_infinity(), _infinity())

    def lower(self) -> Float64:
        """Lower bound, +infinity if empty."""
        return self._lo

    def upper(self) -> Float64:
        """Upper bound, -infinity if empty."""
        return self._hi

    def is_empty(self) -> Bool:
        """True when no finite real lies in the interval."""
        return self._lo > self._hi

    def __eq__(self, other: Self) -> Bool:
        """Set equality, including two empty sets."""
        return self._lo == other._lo and self._hi == other._hi

    def contains(self, x: Float64) -> Bool:
        """Check finite point membership."""
        return isfinite(x) and self._lo <= x and x <= self._hi

    def is_subset(self, other: Self) -> Bool:
        """Include equality. The empty set is a subset of every interval."""
        return other._lo <= self._lo and self._hi <= other._hi

    def overlaps(self, other: Self) -> Bool:
        """True if any point belongs to both sets."""
        return max(self._lo, other._lo) <= min(self._hi, other._hi)

    def intersection(self, other: Self) -> Self:
        """Return the common points."""
        return Self(max(self._lo, other._lo), min(self._hi, other._hi))

    def hull(self, other: Self) -> Self:
        """Smallest interval containing both sets."""
        return Self(min(self._lo, other._lo), max(self._hi, other._hi))

    def __neg__(self) -> Self:
        """Reflect through zero."""
        return Self(-self._hi, -self._lo)

    def __add__(self, other: Self) -> Self:
        """Outward enclosure of pairwise sums."""
        if self.is_empty() or other.is_empty():
            return Self()
        return Self(
            _sum[False](self._lo, other._lo), _sum[True](self._hi, other._hi)
        )

    def __sub__(self, other: Self) -> Self:
        """Outward enclosure of pairwise differences."""
        return self + (-other)

    def __mul__(self, other: Self) -> Self:
        """Outward enclosure of pairwise products. Zero times an unbounded interval is zero.
        """
        if self.is_empty() or other.is_empty():
            return Self()
        var a = self._lo
        var b = self._hi
        var c = other._lo
        var d = other._hi
        if a >= 0:
            return Self(
                _mul[False](b if c < 0 else a, c),
                _mul[True](b if d > 0 else a, d),
            )
        if b <= 0:
            return Self(
                _mul[False](a if d > 0 else b, d),
                _mul[True](a if c < 0 else b, c),
            )
        if c >= 0:
            return Self(_mul[False](a, d), _mul[True](b, d))
        if d <= 0:
            return Self(_mul[False](b, c), _mul[True](a, c))
        return Self(
            min(_mul[False](a, d), _mul[False](b, c)),
            max(_mul[True](a, c), _mul[True](b, d)),
        )

    def _positive(self, c: Float64, d: Float64) -> Self:
        return Self(
            _divide[False](self._lo, c if self._lo < 0 else d),
            _divide[True](self._hi, c if self._hi > 0 else d),
        )

    def split_divide(self, other: Self) -> Tuple[Self, Self]:
        """Enclose divisions by nonzero members of other.

        Return zero, one or two ordered components, placing unused
        empty intervals last. Merge components that touch after rounding.
        """
        if self.is_empty() or other.is_empty():
            return Self(), Self()
        var c = other._lo
        var d = other._hi
        if c >= 0:
            if d == 0:
                return Self(), Self()
            return self._positive(c, d), Self()
        if d <= 0:
            return (-self)._positive(-d, -c), Self()
        var a = (-self)._positive(0, -c)
        var b = self._positive(0, d)
        if a.overlaps(b):
            return a.hull(b), Self()
        if a._lo < b._lo:
            return a, b
        return b, a

    def __truediv__(self, other: Self) -> Self:
        """Connected hull of all defined quotients. A zero divisor alone gives empty.
        """
        var (a, b) = self.split_divide(other)
        return a.hull(b)

    def absolute(self) -> Self:
        """Enclose the absolute values."""
        if self._lo >= 0:
            return self
        if self._hi <= 0:
            return -self
        return Self(0, max(-self._lo, self._hi))

    def square(self) -> Self:
        """Enclose x squared with both factors the same point."""
        if self.is_empty():
            return Self()
        var a = self.absolute()
        return Self(_mul[False](a._lo, a._lo), _mul[True](a._hi, a._hi))

    def sqrt(self) -> Self:
        """Enclose square roots of the nonnegative points."""
        if self._hi < 0:
            return Self()
        return Self(
            _root[False](max(self._lo, Float64(0))), _root[True](self._hi)
        )

    def certainly[relation: IntervalRelation](self, other: Self) -> Bool:
        """Require two nonempty operands and the relation on every point pair.
        """
        if self.is_empty() or other.is_empty():
            return False
        comptime R = IntervalRelation
        comptime if relation == R.lt:
            return self._hi < other._lo
        elif relation == R.le:
            return self._hi <= other._lo
        elif relation == R.ge:
            return self._lo >= other._hi
        elif relation == R.gt:
            return self._lo > other._hi
        elif relation == R.eq:
            return self._lo == self._hi and self == other
        else:
            return not self.overlaps(other)

    def possibly[relation: IntervalRelation](self, other: Self) -> Bool:
        """True if some pair of points satisfies the relation."""
        if self.is_empty() or other.is_empty():
            return False
        comptime R = IntervalRelation
        comptime if relation == R.lt:
            return self._lo < other._hi
        elif relation == R.le:
            return self._lo <= other._hi
        elif relation == R.ge:
            return self._hi >= other._lo
        elif relation == R.gt:
            return self._hi > other._lo
        elif relation == R.eq:
            return self.overlaps(other)
        else:
            return not self.certainly[R.eq](other)


def interval_horner(
    coefficients: ImmSpan[RealInterval, _], x: RealInterval
) -> RealInterval:
    """Evaluate increasing-degree coefficients with interval operations.

    Empty x gives empty. No coefficients means the zero polynomial.
    Borrow without retention. O(n+1) time and constant work space.
    """
    if x.is_empty():
        return RealInterval()
    if not coefficients:
        return RealInterval(0)
    var result = coefficients[len(coefficients) - 1]
    for i in range(len(coefficients) - 2, -1, -1):
        result = result * x + coefficients[i]
    return result


def _advance[
    w: Int, up: Bool
](x: SIMD[.float64, w], move: SIMD[.bool, w]) -> SIMD[.float64, w]:
    var target = SIMD[.float64, w](_infinity() if up else -_infinity())
    return move.select(nextafter(x, target), x)


def _group[
    w: Int
](
    coeffs: ImmSpan[RealInterval, _],
    xs: ImmSpan[RealInterval, _],
    i: Int,
    mut output: List[RealInterval],
) -> Bool:
    # Operate only on complete groups of bounded arguments. A tiny
    # product, an empty interval or an overflow retries the scalar path.
    comptime V = SIMD[.float64, w]
    var c = V(0)
    var d = V(0)
    comptime for j in range(w):
        c[j] = xs[i + j]._lo
        d[j] = xs[i + j]._hi
    if not (isfinite(c) & isfinite(d)).reduce_and():
        return False
    var a = V(coeffs[len(coeffs) - 1]._lo)
    var b = V(coeffs[len(coeffs) - 1]._hi)
    for k in range(len(coeffs) - 2, -1, -1):
        var ac = a * c
        var ad = a * d
        var bc = b * c
        var bd = b * d
        var lo = min(min(ac, ad), min(bc, bd))
        var hi = max(max(ac, ad), max(bc, bd))
        var tiny = (
            (abs(ac).lt(1e-289) & a.ne(0) & c.ne(0))
            | (abs(ad).lt(1e-289) & a.ne(0) & d.ne(0))
            | (abs(bc).lt(1e-289) & b.ne(0) & c.ne(0))
            | (abs(bd).lt(1e-289) & b.ne(0) & d.ne(0))
        )
        if (tiny | ~isfinite(lo) | ~isfinite(hi)).reduce_or():
            return False
        # A tie in the rounded endpoints can hide different residuals.
        # Test all producing corners before moving the chosen bound.
        var e0 = a.fma(c, -ac)
        var e1 = a.fma(d, -ad)
        var e2 = b.fma(c, -bc)
        var e3 = b.fma(d, -bd)
        var down = (
            (lo.eq(ac) & e0.lt(0))
            | (lo.eq(ad) & e1.lt(0))
            | (lo.eq(bc) & e2.lt(0))
            | (lo.eq(bd) & e3.lt(0))
        )
        var up = (
            (hi.eq(ac) & e0.gt(0))
            | (hi.eq(ad) & e1.gt(0))
            | (hi.eq(bc) & e2.gt(0))
            | (hi.eq(bd) & e3.gt(0))
        )
        var (l, el) = _compensated_add[w](
            _advance[w, False](lo, down), V(0), V(coeffs[k]._lo)
        )
        var (h, eh) = _compensated_add[w](
            _advance[w, True](hi, up), V(0), V(coeffs[k]._hi)
        )
        a = _advance[w, False](l, el.lt(0))
        b = _advance[w, True](h, eh.gt(0))
        if not (isfinite(a) & isfinite(b)).reduce_and():
            return False
    comptime for j in range(w):
        output.append(RealInterval(a[j], b[j]))
    return True


def interval_horner_many[
    width: Int = min(8, simd_width_of[Float64]())
](coefficients: ImmSpan[RealInterval, _], xs: ImmSpan[RealInterval, _]) -> List[
    RealInterval
]:
    """Own the enclosures for m arguments and n coefficients.

    Borrow both spans for this call. Use widths 1, 2, 4 or 8 and
    O(m*(n+1)+1) time with constant work space beyond the O(m+1) output.
    """
    comptime assert width in (1, 2, 4, 8), "invalid interval width"
    var result = List[RealInterval](capacity=len(xs))
    var i = 0
    comptime if width > 1:
        if len(xs) >= width and len(coefficients) > 1:
            var bounded = True
            for c in coefficients:
                if not isfinite(c._lo) or not isfinite(c._hi):
                    bounded = False
                    break
            if bounded:
                while len(xs) - i >= width:
                    if not _group[width](coefficients, xs, i, result):
                        for j in range(i, i + width):
                            result.append(interval_horner(coefficients, xs[j]))
                    i += width
    for j in range(i, len(xs)):
        result.append(interval_horner(coefficients, xs[j]))
    return result^
