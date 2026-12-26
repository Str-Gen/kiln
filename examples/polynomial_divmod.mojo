"""Divide x² + 2x + 3 by x + 1 in the field of seven elements."""

from datastructures import Polynomial, PrimePolynomialField, polynomial_divmod


def main() raises:
    comptime P = Polynomial[PrimePolynomialField[7]]
    var a: Array[UInt64, 3] = [3, 2, 1]
    var b: Array[UInt64, 2] = [1, 1]
    var quotient, remainder = polynomial_divmod(P(Span(a)), P(Span(b)))
    print(quotient.coefficient(0), quotient.coefficient(1))  # 1 1
    print(remainder.coefficient(0))  # 2
