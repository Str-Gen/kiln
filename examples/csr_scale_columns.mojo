"""Apply sparse column weights to a table with a large feature space."""

from datastructures import (
    CSRMatrix,
    SparseEntry,
    SparseVector,
    SparseVectorEntry,
    csr_scale_columns,
)


def main() raises:
    var entries: List[SparseEntry] = [
        SparseEntry(0, 200, 7),
        SparseEntry(1, 10, 5),
        SparseEntry(1, 200, -2),
    ]
    var a = CSRMatrix(2, 1_000_000_000, entries)
    var weights: List[SparseVectorEntry] = [SparseVectorEntry(200, 0.5)]
    var b = csr_scale_columns[4](a, SparseVector(a.cols(), weights))
    print(b.rows(), b.cols(), b.nnz())
    print(b[0, 200], b[1, 200])
