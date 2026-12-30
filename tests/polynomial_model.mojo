"""Coefficient field and operands for polynomial algorithms with cutoffs."""

from datastructures import PolynomialField, PrimePolynomialField


struct EagerField[modulus: UInt64](PolynomialField):
    """Prime field that uses products at every size."""

    comptime Value = UInt64
    comptime Base = PrimePolynomialField[Self.modulus]

    @staticmethod
    def zero() -> UInt64:
        return 0

    @staticmethod
    def one() -> UInt64:
        return 1

    @staticmethod
    def is_zero(value: UInt64) -> Bool:
        return value == 0

    @staticmethod
    def normalize(value: UInt64) raises -> UInt64:
        return Self.Base.normalize(value)

    @staticmethod
    def add(a: UInt64, b: UInt64) raises -> UInt64:
        return Self.Base.add(a, b)

    @staticmethod
    def subtract(a: UInt64, b: UInt64) raises -> UInt64:
        return Self.Base.subtract(a, b)

    @staticmethod
    def multiply(a: UInt64, b: UInt64) raises -> UInt64:
        return Self.Base.multiply(a, b)

    @staticmethod
    def divide(a: UInt64, b: UInt64) raises -> UInt64:
        return Self.Base.divide(a, b)

    @staticmethod
    def division_cutoff() -> Int:
        return 1

    @staticmethod
    def gcd_cutoff() -> Int:
        return 1


def terms(
    count: Int, modulus: UInt64, sparse: Bool, mut seed: UInt64
) -> List[UInt64]:
    # Random residues with a nonzero leading one, mostly zero if sparse.
    var values = List[UInt64](capacity=count)
    for _ in range(count):
        seed = seed * UInt64(6364136223846793005) + 1442695040888963407
        var zero = sparse and (seed >> 40) % 8 != 0
        values.append(0 if zero else (seed >> 20) % modulus)
    if count:
        values[count - 1] = 1 + (seed >> 24) % (modulus - 1)
    return values^
