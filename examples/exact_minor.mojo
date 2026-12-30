"""Evaluate a determinant and one matrix minor without narrowing."""

from std.collections import Array
from datastructures import ArrayMatrixView, exact_determinant, exact_minor


def main() raises:
    var data: Array[Array[Int64, 3], 3] = [[2, 3, 5], [0, 7, 11], [0, 0, 13]]
    var a = ArrayMatrixView(data)
    print(exact_determinant(a), exact_minor(a, 0, 0))
