"""Scalar-policy 3D cross products over fixed vector sources."""

from std.math import isfinite
from .fixed_vector import VectorRead


trait CrossProductPolicy:
    """Arithmetic policy for an oriented difference of two products."""

    comptime Input: Copyable & Deinitable
    comptime Output: Movable & Deinitable

    @staticmethod
    def difference_of_products(
        a: Self.Input, b: Self.Input, c: Self.Input, d: Self.Input
    ) raises -> Self.Output:
        ...


struct ExactInt64Cross(CrossProductPolicy):
    """Exact signed-64-bit inputs and signed-128-bit results."""

    comptime Input = Int64
    comptime Output = SIMD[DType.int128, 1]

    @staticmethod
    def difference_of_products(
        a: Int64, b: Int64, c: Int64, d: Int64
    ) raises -> Self.Output:
        return Self.Output(a) * Self.Output(b) - Self.Output(c) * Self.Output(d)


struct CheckedFloat64Cross(CrossProductPolicy):
    """Finite Float64 inputs and rounded products and difference."""

    comptime Input = Float64
    comptime Output = Float64

    @staticmethod
    def difference_of_products(
        a: Float64, b: Float64, c: Float64, d: Float64
    ) raises -> Float64:
        if not (isfinite(a) and isfinite(b) and isfinite(c) and isfinite(d)):
            raise Error("nonfinite cross-product coordinate")
        var left = a * b
        var right = c * d
        var result = left - right
        if not (isfinite(left) and isfinite(right) and isfinite(result)):
            raise Error("cross-product arithmetic overflow")
        return result


def cross_product[
    A: VectorRead,
    B: VectorRead,
    //,
    Policy: CrossProductPolicy = ExactInt64Cross,
](a: A, b: B) raises -> Array[Policy.Output, 3]:
    """Return the signed cross product of two fixed three-coordinate vectors.

    Require matching policy coordinate types and dimensions at compile time.
    O(1) reads, arithmetic and result space, plus element/policy costs. No
    mutation or retained references. Propagate source and policy errors.
    """
    comptime assert A.dimension == 3 and B.dimension == 3
    comptime assert A.Element == Policy.Input and B.Element == Policy.Input
    var a0 = a.read(0)
    var a1 = a.read(1)
    var a2 = a.read(2)
    var b0 = b.read(0)
    var b1 = b.read(1)
    var b2 = b.read(2)
    var x = Policy.difference_of_products(
        rebind[Policy.Input](a1),
        rebind[Policy.Input](b2),
        rebind[Policy.Input](a2),
        rebind[Policy.Input](b1),
    )
    var y = Policy.difference_of_products(
        rebind[Policy.Input](a2),
        rebind[Policy.Input](b0),
        rebind[Policy.Input](a0),
        rebind[Policy.Input](b2),
    )
    var z = Policy.difference_of_products(
        rebind[Policy.Input](a0),
        rebind[Policy.Input](b1),
        rebind[Policy.Input](a1),
        rebind[Policy.Input](b0),
    )
    return [x^, y^, z^]
