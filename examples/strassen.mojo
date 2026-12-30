"""Multiply large matrices with Strassen's algorithm."""

from datastructures import MatrixView, matmul, strassen


def main() raises:
    var n = 200
    var data = List[Float64](capacity=n * n)
    for i in range(n * n):
        data.append(Float64(i % 7 - 3))
    var a = MatrixView(Span(data), n, n)
    var c = strassen[4](a, a.transpose())
    # Small integers stay exact, so both methods agree.
    print(c[0], c[1], c == matmul[4](a, a.transpose()))
