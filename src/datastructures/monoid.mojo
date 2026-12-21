"""Shared algebra for ordered reductions and range queries."""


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


struct IntSum(Monoid):
    """Integer sum with zero identity; require representable intermediate sums.
    """

    comptime Value = Int

    @staticmethod
    def identity() -> Int:
        return 0

    @staticmethod
    def combine(left: Int, right: Int) -> Int:
        return left + right


struct IntMin(IdempotentMonoid):
    """Integer minimum, with the largest signed Int as identity."""

    comptime Value = Int

    @staticmethod
    def identity() -> Int:
        return Int.max

    @staticmethod
    def combine(left: Int, right: Int) -> Int:
        return min(left, right)


struct IntMax(IdempotentMonoid):
    """Integer maximum, with the smallest signed Int as identity."""

    comptime Value = Int

    @staticmethod
    def identity() -> Int:
        return Int.min

    @staticmethod
    def combine(left: Int, right: Int) -> Int:
        return max(left, right)
