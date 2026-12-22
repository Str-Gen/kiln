"""Sparse matrices built from coordinate triples."""

from datastructures import (
    BandedMatrix,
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

    var offset: List[SparseEntry] = [
        SparseEntry(2, 3, 14),
        SparseEntry(1, 0, 4),
    ]
    var combined = matrix.scaled_add(CSRMatrix(3, 4, offset), 1, -0.5)
    print(combined.nnz(), combined[1, 0], combined[2, 3])

    var tri = BandedMatrix(4, 4, 1, 1)
    for i in range(4):
        tri.set(i, i, 2)
        if i > 0:
            tri.set(i, i - 1, -1)
            tri.set(i - 1, i, -1)
    var x: List[Float64] = [1, 2, 3, 4]
    print(tri.stored_count(), tri.matvec(x))
