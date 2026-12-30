"""Read the first superdiagonal of a rectangular sparse matrix."""

from datastructures import CSRMatrix, SparseEntry, csr_diagonal


def main() raises:
    var entries: List[SparseEntry] = [
        SparseEntry(0, 1, 7),
        SparseEntry(2, 3, -2),
        SparseEntry(1, 1, 5),
    ]
    var a = CSRMatrix(3, 5, entries)
    var d = csr_diagonal(a, 1)
    print(len(d), d.nnz())
    for k in range(d.nnz()):
        print(d.indices()[k], d.values()[k])
