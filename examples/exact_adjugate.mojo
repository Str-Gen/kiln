"""Obtain an integer adjugate and its shared denominator in one call."""

from std.collections import Array
from datastructures import ArrayMatrixView, exact_adjugate_and_determinant


def main() raises:
    var data: Array[Array[Int, 2], 2] = [[4, 7], [2, 6]]
    var adj, d = exact_adjugate_and_determinant(ArrayMatrixView(data))
    print(adj[0][0], adj[0][1], d)
