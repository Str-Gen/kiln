"""Compute a sum without rounding intermediate fractions."""
from datastructures import BigRational


def main() raises:
    var a = BigRational(1, 6)
    var b = BigRational(1, 15)
    print(a + b, a - b)
