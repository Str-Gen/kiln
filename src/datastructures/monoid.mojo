"""Shared algebra for ordered reductions and range queries."""


from std.memory import bitcast


trait Monoid:
    """Pure, non-raising ordered combine with an associative law and identity.

    Value copies must have independent value semantics. The caller supplies
    and maintains the laws; the compiler only checks the signatures.
    """

    comptime Value: Copyable & Deinitable

    @staticmethod
    def identity() -> Self.Value:
        ...

    @staticmethod
    def combine(left: Self.Value, right: Self.Value) -> Self.Value:
        ...


trait IdempotentMonoid(Monoid):
    """Monoid additionally promising combine(x,x) == x; caller proves laws."""

    pass


trait LaneMonoid(Monoid):
    """A monoid on Scalar[dtype] with a pure pointwise combine.

    Require each result lane to agree with combine on the corresponding
    inputs, including width one. Use O(w) work. Every unseeded subgroup
    and seeded prefix must be defined under reassociation. Integer sum
    uses modular arithmetic internally to allow wide unseeded subgroups.
    """

    comptime dtype: DType

    @staticmethod
    def combine_lanes[
        w: Int
    ](left: SIMD[Self.dtype, w], right: SIMD[Self.dtype, w]) -> SIMD[
        Self.dtype, w
    ]:
        ...


struct IntSum(LaneMonoid):
    """Integer sum with zero identity; require representable intermediate sums.
    """

    comptime Value = Int

    @staticmethod
    def identity() -> Int:
        return 0

    @staticmethod
    def combine(left: Int, right: Int) -> Int:
        return left + right

    comptime dtype = DType.int

    @staticmethod
    def combine_lanes[
        w: Int
    ](left: SIMD[.int, w], right: SIMD[.int, w]) -> SIMD[.int, w]:
        """Add modulo the machine word size."""
        return bitcast[.int](bitcast[.uint](left) + bitcast[.uint](right))


struct IntMin(IdempotentMonoid, LaneMonoid):
    """Integer minimum, with the largest signed Int as identity."""

    comptime Value = Int

    @staticmethod
    def identity() -> Int:
        return Int.max

    @staticmethod
    def combine(left: Int, right: Int) -> Int:
        return min(left, right)

    comptime dtype = DType.int

    @staticmethod
    def combine_lanes[
        w: Int
    ](left: SIMD[.int, w], right: SIMD[.int, w]) -> SIMD[.int, w]:
        """Take the smaller value in each lane."""
        return left.lt(right).select(left, right)


struct IntMax(IdempotentMonoid, LaneMonoid):
    """Integer maximum, with the smallest signed Int as identity."""

    comptime Value = Int

    @staticmethod
    def identity() -> Int:
        return Int.min

    @staticmethod
    def combine(left: Int, right: Int) -> Int:
        return max(left, right)

    comptime dtype = DType.int

    @staticmethod
    def combine_lanes[
        w: Int
    ](left: SIMD[.int, w], right: SIMD[.int, w]) -> SIMD[.int, w]:
        """Take the larger value in each lane."""
        return left.gt(right).select(left, right)
