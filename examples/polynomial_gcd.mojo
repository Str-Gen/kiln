"""Find the monic common factor of (x + 1)² and 3(x + 1)(x + 2)."""

from datastructures import Polynomial, PrimePolynomialField, polynomial_gcd


def main() raises:
    comptime P = Polynomial[PrimePolynomialField[7]]
    var a: Array[UInt64, 3] = [1, 2, 1]
    var b: Array[UInt64, 3] = [6, 9, 3]
    var g = polynomial_gcd(P(Span(a)), P(Span(b)))
    print(g.coefficient(0), g.coefficient(1))  # 1 1
