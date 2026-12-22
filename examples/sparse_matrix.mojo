"""Sparse matrices built from coordinate triples."""

from datastructures import (
    CSRMatrix,
    SparseEntry,
)


def main() raises:
    var data: List[SparseEntry] = [
        SparseEntry(2, 1, 5),
        SparseEntry(0, 2, -3),
        SparseEntry(2, 1, -5),
        SparseEntry(2, 3, 7),
    ]
    var matrix = CSRMatrix(3, 4, data)
    print(matrix.nnz(), matrix[0, 2], matrix[2, 1])
    for i in range(matrix.rows()):
        var offsets = matrix.row_offsets()
        for k in range(offsets[i], offsets[i + 1]):
            print(i, matrix.column_indices()[k], matrix.values()[k])

    var swapped = matrix.transpose()
    print(swapped.rows(), swapped.cols(), swapped[3, 2])
