"""Canonical signed fractions with checked, double-width arithmetic."""

from std.collections import ImmSpan
from std.hash import Hasher
from ._wide_integer import _twice
from .integer_factors import _gcd_unsigned, gcd_magnitude


enum RationalError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid operations, incompatible batches or unrepresentable results."""

    case zero_denominator
    case division_by_zero
    case overflow
    case length_mismatch


struct FixedRational[dtype: DType](
    Comparable, Hashable, ImplicitlyCopyable, Writable
):
    """Own a reduced fraction over signed 8, 16, 32 or 64 bit integers.

    The denominator is positive and zero is 0/1. All arithmetic
    returns a new value and raises overflow only when a reduced
    component does not fit. No allocation. O(1) space.
    """

    comptime T = Scalar[Self.dtype]
    comptime W = Scalar[_twice[Self.dtype]()]
    var _n: Self.T
    var _d: Self.T

    def __init__(out self):
        """Construct zero in O(1)."""
        comptime assert (
            Self.dtype.is_signed()
        ), "rational storage must be signed"
        self._n = 0
        self._d = 1

    def __init__(
        out self, numerator: Self.T, denominator: Self.T = 1
    ) raises RationalError:
        """Reduce, then move the sign to the numerator.

        Reject a zero denominator. O(log(M+1)) word operations for
        maximum input magnitude M, including the signed minimum.
        """
        comptime assert (
            Self.dtype.is_signed()
        ), "rational storage must be signed"
        if denominator == 0:
            raise RationalError.zero_denominator
        var g = gcd_magnitude(Int64(numerator), Int64(denominator))
        self = Self._canonical(
            Self._cancel(numerator, g), Self._cancel(denominator, g)
        )

    @staticmethod
    @inline(.always)
    def _cancel(x: Self.T, factor: UInt64) -> Self.W:
        # The positive factor divides x. Only |min| cannot itself be
        # represented in T, and its only multiples here are min and 0.
        if factor == 1:
            return Self.W(x)
        if factor > UInt64(Self.T.max):
            return Self.W(0) if x == 0 else Self.W(-1)
        return Self.W(x / Self.T(factor))

    @staticmethod
    def _canonical(var n: Self.W, var d: Self.W) raises RationalError -> Self:
        # All callers produce coprime components and a nonzero denominator.
        if d < 0:
            n = -n
            d = -d
        if (
            n < Self.W(Self.T.min)
            or n > Self.W(Self.T.max)
            or d > Self.W(Self.T.max)
        ):
            raise RationalError.overflow
        var q = Self()
        q._n = Self.T(n)
        q._d = Self.T(d)
        return q

    def numerator(self) -> Self.T:
        """Return the signed numerator by value in O(1)."""
        return self._n

    def denominator(self) -> Self.T:
        """Return the positive denominator by value in O(1)."""
        return self._d

    def __eq__(self, other: Self) -> Bool:
        """Compare canonical components in O(1)."""
        return self._n == other._n and self._d == other._d

    def __lt__(self, other: Self) -> Bool:
        """Order by exact widened cross products in O(1)."""
        return Self.W(self._n) * Self.W(other._d) < Self.W(other._n) * Self.W(
            self._d
        )

    def __hash__(self, mut hasher: Some[Hasher]):
        """Hash both canonical components into hasher in O(1)."""
        self._n.__hash__(hasher)
        self._d.__hash__(hasher)

    def write_to(self, mut writer: Some[Writer]):
        """Write n/d, including /1, in constant space and time for fixed width.
        """
        writer.write(self._n, "/", self._d)

    def __neg__(self) raises RationalError -> Self:
        """Negate exactly in O(1), rejecting the signed minimum."""
        return Self._canonical(-Self.W(self._n), Self.W(self._d))

    def reciprocal(self) raises RationalError -> Self:
        """Return the inverse in O(1), rejecting zero and overflow."""
        if self._n == 0:
            raise RationalError.division_by_zero
        return Self._canonical(Self.W(self._d), Self.W(self._n))

    def _sum[subtract: Bool](self, other: Self) raises RationalError -> Self:
        var g = _gcd_unsigned(UInt64(self._d), UInt64(other._d))
        var u = Self._cancel(self._d, g)
        var v = Self._cancel(other._d, g)
        var left = Self.W(self._n) * v
        var right = Self.W(other._n) * u
        var n = left - right if subtract else left + right
        # The numerator is coprime to both u and v. Only g can
        # contain an additional factor. Its remainder fits in one word.
        if g > 1:
            var h = _gcd_unsigned(g, UInt64(abs(n) % Self.W(g)))
            if h > 1:
                return Self._canonical(
                    n / Self.W(h), u * Self._cancel(other._d, h)
                )
        return Self._canonical(n, u * Self.W(other._d))

    def __add__(self, other: Self) raises RationalError -> Self:
        """Add in O(log(M+1)) word operations for largest magnitude M."""
        return self._sum[False](other)

    def __sub__(self, other: Self) raises RationalError -> Self:
        """Subtract in O(log(M+1)) word operations without negating other."""
        return self._sum[True](other)

    def _product(self, n: Self.T, d: Self.T) raises RationalError -> Self:
        var g = gcd_magnitude(Int64(self._n), Int64(d))
        var h = gcd_magnitude(Int64(n), Int64(self._d))
        return Self._canonical(
            Self._cancel(self._n, g) * Self._cancel(n, h),
            Self._cancel(self._d, h) * Self._cancel(d, g),
        )

    def __mul__(self, other: Self) raises RationalError -> Self:
        """Cross-cancel then multiply in O(log(M+1)) word operations."""
        return self._product(other._n, other._d)

    def __truediv__(self, other: Self) raises RationalError -> Self:
        """Divide in O(log(M+1)) word operations, rejecting zero divisors."""
        if other._n == 0:
            raise RationalError.division_by_zero
        return self._product(other._d, other._n)


comptime Rational = FixedRational[DType.int64]


def compare_rationals[
    dtype: DType, //, width: Int = 1
](
    lhs: ImmSpan[FixedRational[dtype], _], rhs: ImmSpan[FixedRational[dtype], _]
) raises RationalError -> List[Int8]:
    """Return −1, 0 or 1 for each less, equal or greater pair.

    Borrow equal-length spans, including empty or overlapping ones.
    Reject mismatched lengths before allocating. O(n) word operations,
    O(n) owned result and O(width) scratch for widths 1, 2, 4, 8, 16.
    """
    comptime assert width in (1, 2, 4, 8, 16), "invalid rational width"
    var n = len(lhs)
    if n != len(rhs):
        raise RationalError.length_mismatch
    var result = List[Int8](length=n, fill=0)
    var i = 0
    comptime if width > 1:
        comptime V = SIMD[dtype, width]
        comptime wide = _twice[dtype]()
        var dest = result.unsafe_ptr()
        while i <= n - width:
            var a = V(0)
            var b = V(0)
            var c = V(0)
            var d = V(0)
            comptime for j in range(width):
                a[j] = lhs[i + j]._n
                b[j] = lhs[i + j]._d
                c[j] = rhs[i + j]._n
                d[j] = rhs[i + j]._d
            var l = a.cast[wide]() * d.cast[wide]()
            var r = c.cast[wide]() * b.cast[wide]()
            var cmp = l.gt(r).cast[.int8]() - l.lt(r).cast[.int8]()
            # SAFETY: the entire group lies within n initialized bytes.
            dest.unsafe_store[width=width, alignment=1](i, cmp)
            i += width
    while i < n:
        result[i] = Int8(Int(lhs[i] > rhs[i]) - Int(lhs[i] < rhs[i]))
        i += 1
    return result^
