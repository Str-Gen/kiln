"""Read the reduced coefficients of a fixed rational inverse."""

from std.collections import Array
from datastructures import ArrayMatrixView, exact_inverse


def main() raises:
    var data: Array[Array[Int, 2], 2] = [[4, 7], [2, 6]]
    var x = exact_inverse(ArrayMatrixView(data))
    print(x[0][0], x[0][1], x[1][0], x[1][1])
