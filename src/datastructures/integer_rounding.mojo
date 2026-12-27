"""Stateless policies for floating-point and exact quotient rounding."""

from std.math import trunc, floor, ceil, round


trait IntegerRounding:
    """Map each finite Float32 or Float64 to an integral value of that type.

    Implement a pure rule, independent of lane position and width. Return
    a finite integral value for every finite input, including zero. The
    conversion kernel substitutes zero for invalid and inactive inputs.
    """

    @staticmethod
    def apply[d: DType, w: Int](x: SIMD[d, w]) -> SIMD[d, w]:
        """Round w independent inputs in O(w) work and storage."""
        ...


trait TickRounding:
    """Decide whether an exact nonnegative tick magnitude rounds upward.

    The caller supplies the original sign, parity of the truncated
    magnitude and 0 <= remainder < denominator. Return False for an
    exact result. Do not retain arguments or change external state.
    """

    @staticmethod
    def increment(
        negative: Bool, odd: Bool, remainder: UInt128, denominator: UInt128
    ) -> Bool:
        """Return True to add one to the magnitude before applying its sign."""
        ...


struct Truncate(IntegerRounding, TickRounding):
    """Round toward zero."""

    @staticmethod
    def increment(
        negative: Bool, odd: Bool, remainder: UInt128, denominator: UInt128
    ) -> Bool:
        """Apply the same rule to an exact quotient and remainder."""
        return False

    @staticmethod
    @inline(.always)
    def apply[d: DType, w: Int](x: SIMD[d, w]) -> SIMD[d, w]:
        """Round w finite lanes independently in O(w) work and storage."""
        return trunc(x)


struct RoundEven(IntegerRounding, TickRounding):
    """Round to nearest, breaking ties toward the even integer."""

    @staticmethod
    def increment(
        negative: Bool, odd: Bool, remainder: UInt128, denominator: UInt128
    ) -> Bool:
        """Apply the same rule to an exact quotient and remainder."""
        var rest = denominator - remainder
        return remainder > rest or (odd and remainder == rest)

    @staticmethod
    @inline(.always)
    def apply[d: DType, w: Int](x: SIMD[d, w]) -> SIMD[d, w]:
        """Round w finite lanes independently in O(w) work and storage."""
        return round(x)


struct RoundDown(IntegerRounding, TickRounding):
    """Round toward negative infinity."""

    @staticmethod
    def increment(
        negative: Bool, odd: Bool, remainder: UInt128, denominator: UInt128
    ) -> Bool:
        """Apply the same rule to an exact quotient and remainder."""
        return negative and remainder != 0

    @staticmethod
    @inline(.always)
    def apply[d: DType, w: Int](x: SIMD[d, w]) -> SIMD[d, w]:
        """Round w finite lanes independently in O(w) work and storage."""
        return floor(x)


struct RoundUp(IntegerRounding, TickRounding):
    """Round toward positive infinity."""

    @staticmethod
    def increment(
        negative: Bool, odd: Bool, remainder: UInt128, denominator: UInt128
    ) -> Bool:
        """Apply the same rule to an exact quotient and remainder."""
        return not negative and remainder != 0

    @staticmethod
    @inline(.always)
    def apply[d: DType, w: Int](x: SIMD[d, w]) -> SIMD[d, w]:
        """Round w finite lanes independently in O(w) work and storage."""
        return ceil(x)
