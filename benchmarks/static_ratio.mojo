"""Compile a grid of rational operations and emit one checksum.

Time compilation for this driver. A runtime loop would measure printing,
since all the arithmetic can be evaluated during specialization.
"""
from datastructures import StaticRatio


def _fingerprint[a: Int, b: Int, c: Int, d: Int]() -> UInt64:
    comptime x = StaticRatio[a, b]()
    comptime y = StaticRatio[c, d]()
    comptime A = type_of(x)
    comptime B = type_of(y)
    comptime S = type_of(x + y)
    comptime D = type_of(x - y)
    comptime P = type_of(x * y)
    comptime Q = type_of(x / y)
    comptime G = type_of(x.gcd(y))
    var h = UInt64(0)
    comptime for term in [
        A.numerator,
        A.denominator,
        B.numerator,
        B.denominator,
        S.numerator,
        S.denominator,
        D.numerator,
        D.denominator,
        P.numerator,
        P.denominator,
        Q.numerator,
        Q.denominator,
        G.numerator,
        G.denominator,
        Int(x < y),
        Int(x == y),
        Int(x > y),
    ]:
        h = h * 1099511628211 + UInt64(term)
    return h


def _grid[count: Int]() -> UInt64:
    var h = UInt64(0)
    comptime for j in range(count):
        h = (
            h * 1099511628211
            + _fingerprint[
                (j * 17) % 47 - 23,
                j % 19 + 1,
                1 + (j * 13) % 43,
                -1 - (j * 5) % 29,
            ]()
        )
    return h


def main():
    comptime checksum = _grid[64]()
    print(checksum)
