"""Expand a determinant along one row of cofactors."""

from std.collections import Array
from datastructures import ArrayMatrixView, BigInt, exact_cofactors


def main() raises:
    var a: Array[Array[Int, 3], 3] = [[2, 1, -1], [0, 3, -2], [1, 1, 1]]
    var c = exact_cofactors(ArrayMatrixView(a))
    var d = BigInt()
    for j in range(3):
        d = d + BigInt(a[0][j]) * c[0][j]
    print(d, c[0][1])
