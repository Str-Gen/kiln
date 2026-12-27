"""A signed fraction with a shared thousand-bit factor."""
from datastructures import BigInt, BigRational


def main() raises:
    var factor = (BigInt(1) << 1000) - BigInt(1)
    var rate = BigRational(factor * BigInt(-6), factor * BigInt(-8))
    print(rate.numerator(), rate.denominator())
