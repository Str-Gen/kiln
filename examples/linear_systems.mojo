"""Reuse factors on read-only matrix views."""

from datastructures import (
    tridiagonal_solve,
    QRFactorization,
    CholeskyFactorization,
    MatrixView,
)


def main() raises:
    var a: List[Float64] = [4, 2, 2, 5]
    var rhs: List[Float64] = [6, 7]
    var l = CholeskyFactorization(MatrixView(Span(a), 2, 2))
    print(l.lower(), l.solve(rhs))

    var tall: List[Float64] = [1, 0, 1, 1, 1, 2]
    var qr = QRFactorization(MatrixView(Span(tall), 3, 2))
    print(qr.upper(), qr.first_small_diagonal())

    var y: List[Float64] = [1, 3, 5]
    print(qr.least_squares(y))

    var edge: List[Float64] = [-1]
    var diag: List[Float64] = [2, 2]
    print(tridiagonal_solve(edge, diag, edge, rhs))
