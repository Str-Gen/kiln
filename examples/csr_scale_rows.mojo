"""Weight observations, dropping a row with zero weight."""

from datastructures import CSRMatrix, SparseEntry, csr_scale_rows


def main() raises:
    var entries: List[SparseEntry] = [
        SparseEntry(0, 0, 4),
        SparseEntry(1, 1, 7),
        SparseEntry(2, 0, 5),
    ]
    var a = CSRMatrix(3, 2, entries)
    var weights: List[Float64] = [0.5, 0, -1]
    var weighted = csr_scale_rows[4](a, weights)
    for i in range(weighted.rows()):
        print(weighted[i, 0], weighted[i, 1])
