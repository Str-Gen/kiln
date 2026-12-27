"""Cancel a common factor and invert a rate."""
from datastructures import BigRational


def main() raises:
    var a = BigRational(14, 33)
    var b = BigRational(55, 7)
    print(a * b, a / b, b.reciprocal())
