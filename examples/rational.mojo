"""Combine exact portions, then order several pairs at a time."""

from datastructures import Rational, compare_rationals


def main() raises:
    var a = Rational(1, 3)
    var b = Rational(5, 12)
    var sum = a + b
    print(sum, sum / Rational(2))
    var lhs: List[Rational] = [a, b, sum, a, b]
    var rhs: List[Rational] = [b, a, sum, a, sum]
    print(compare_rationals[4](lhs, rhs))
