from datastructures import CSRMatrix, SparseEntry, csr_lower


def main() raises:
    var entries: List[SparseEntry] = [{1, 0, 2}, {2, 1, -3}]
    var matrix = CSRMatrix(3, 3, entries)
    var lower = csr_lower[True](matrix)
    var rhs: List[Float64] = [1, 4, -3]
    print(lower.solve(rhs))
