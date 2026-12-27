"""Checked integer duration conversion using rational seconds per tick."""
from .integer_factors import _magnitude
from .integer_rounding import TickRounding, Truncate


enum DurationError(Equatable, ImplicitlyCopyable, Writable):
    """The rounded target tick count exceeds the signed Int range."""

    case overflow


def _reduce_period(top: UInt128, bottom: UInt128) -> UInt128:
    # Called only at compile time. Cancel common units before testing
    # whether one or two machine words suffice for the product.
    # Give equal constants separate mutable locals during evaluation.
    var a = top
    var b = bottom
    while b != 0:
        a, b = b, a % b
    return a


def _wide_fraction[
    numerator: UInt128, denominator: UInt128
](magnitude: UInt64,) raises DurationError -> Tuple[UInt128, UInt128]:
    # numerator and denominator are products of positive Int values.
    # An unreduced numerator times the input can exceed two words.
    comptime whole = numerator // denominator
    comptime frac = numerator % denominator
    comptime if whole > UInt128(Int.max) + 1:
        if magnitude:
            raise DurationError.overflow
        return 0, 0
    var q = UInt128(0)
    var r = UInt128(0)
    for i in range(63, -1, -1):
        # Extend the processed prefix by one bit. Before subtracting,
        # r<3*denominator<2^128 and q never exceeds the input magnitude.
        r += r
        if magnitude & (UInt64(1) << UInt64(i)):
            r += frac
        q += q
        if r >= denominator:
            q += 1
            r -= denominator
        if r >= denominator:
            q += 1
            r -= denominator
    return q + UInt128(magnitude) * whole, r


struct TickDuration[numerator: Int, denominator: Int = 1](
    Comparable, ImplicitlyCopyable
):
    """Signed tick count with a positive compile-time period in seconds.

    Only identical periods can compare directly. Use convert to choose
    a common unit and rounding rule. No operations allocate.
    """

    var _count: Int

    def __init__(out self, count: Int):
        """Own one signed tick count in constant space and time."""
        comptime assert (
            Self.numerator > 0 and Self.denominator > 0
        ), "tick period must be positive"
        self._count = count

    def count(self) -> Int:
        """Return the number of ticks in constant time."""
        return self._count

    def __eq__(self, other: Self) -> Bool:
        """Compare equal periods by count in constant time."""
        return self._count == other._count

    def __lt__(self, other: Self) -> Bool:
        """Order equal periods by count in constant time."""
        return self._count < other._count

    def convert[
        n: Int, d: Int = 1, R: TickRounding = Truncate
    ](self) raises DurationError -> TickDuration[n, d]:
        """Convert to n/d seconds per tick with one final rounding.

        Raise overflow only for an unrepresentable result. At most 64
        prefix steps plus one rounding decision. Leave the input unchanged.
        """
        comptime assert n > 0 and d > 0, "tick period must be positive"
        comptime top = UInt128(Self.numerator) * UInt128(d)
        comptime bottom = UInt128(Self.denominator) * UInt128(n)
        comptime divisor = _reduce_period(top, bottom)
        comptime assert (
            divisor > 0
        ), "positive periods require a nonzero divisor"
        comptime a = top // divisor
        comptime b = bottom // divisor
        var magnitude = _magnitude(Int64(self._count))
        var q: UInt128
        var r: UInt128
        comptime if a == b:
            return TickDuration[n, d](self._count)
        elif a <= UInt128(UInt64.max):
            comptime if b <= UInt128(UInt64.max):
                if magnitude <= UInt64.max // UInt64(a):
                    var small = magnitude * UInt64(a)
                    q = UInt128(small // UInt64(b))
                    r = UInt128(small % UInt64(b))
                else:
                    var full = UInt128(magnitude) * a
                    q = full // b
                    r = full % b
            else:
                var product = UInt128(magnitude) * a
                q = product // b
                r = product % b
        else:
            q, r = _wide_fraction[a, b](magnitude)
        var negative = self._count < 0
        if R.increment(negative, Bool(q & 1), r, b):
            q += 1
        if q > UInt128(Int.max) + UInt128(negative):
            raise DurationError.overflow
        return TickDuration[n, d](Int(-Int128(q) if negative else Int128(q)))
