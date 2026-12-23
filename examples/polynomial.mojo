"""Multiply 1 + 2x + 3x² by 1 - x, then evaluate the product at x = 2."""

from datastructures import CheckedIntPolynomialRing, Polynomial


def main() raises:
    comptime P = Polynomial[CheckedIntPolynomialRing]
    var a: Array[Int64, 4] = [1, 2, 3, 0]
    var b: Array[Int64, 2] = [1, -1]
    var p = P(Span(a)).multiply(P(Span(b)))
    print(p.degree(), p.coefficient(3), p.evaluate(2))  # 3 -3 -17
