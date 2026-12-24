"""Stateless, compile-time policies for floating-point conversion."""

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


struct Truncate(IntegerRounding):
    """Round toward zero."""

    @staticmethod
    @inline(.always)
    def apply[d: DType, w: Int](x: SIMD[d, w]) -> SIMD[d, w]:
        """Round w finite lanes independently in O(w) work and storage."""
        return trunc(x)


struct RoundEven(IntegerRounding):
    """Round to nearest, breaking ties toward the even integer."""

    @staticmethod
    @inline(.always)
    def apply[d: DType, w: Int](x: SIMD[d, w]) -> SIMD[d, w]:
        """Round w finite lanes independently in O(w) work and storage."""
        return round(x)


struct RoundDown(IntegerRounding):
    """Round toward negative infinity."""

    @staticmethod
    @inline(.always)
    def apply[d: DType, w: Int](x: SIMD[d, w]) -> SIMD[d, w]:
        """Round w finite lanes independently in O(w) work and storage."""
        return floor(x)


struct RoundUp(IntegerRounding):
    """Round toward positive infinity."""

    @staticmethod
    @inline(.always)
    def apply[d: DType, w: Int](x: SIMD[d, w]) -> SIMD[d, w]:
        """Round w finite lanes independently in O(w) work and storage."""
        return ceil(x)
