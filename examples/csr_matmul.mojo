from datastructures import CSRMatrix, SparseEntry, csr_matmul


def main() raises:
    var left: List[SparseEntry] = [
        SparseEntry(0, 0, 2),
        SparseEntry(0, 1, -1),
        SparseEntry(1, 1, 3),
    ]
    var right: List[SparseEntry] = [
        SparseEntry(0, 2, 4),
        SparseEntry(1, 0, 5),
        SparseEntry(1, 2, 8),
    ]
    var a = CSRMatrix(2, 2, left)
    var b = CSRMatrix(2, 3, right)
    var c = csr_matmul[4](a, b)
    print(c.nnz(), c[0, 0], c[0, 2], c[1, 2])
