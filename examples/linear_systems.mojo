"""Reuse factors on read-only matrix views."""

from datastructures import (
    CholeskyFactorization,
    MatrixView,
)


def main() raises:
    var a: List[Float64] = [4, 2, 2, 5]
    var rhs: List[Float64] = [6, 7]
    var l = CholeskyFactorization(MatrixView(Span(a), 2, 2))
    print(l.lower(), l.solve(rhs))
