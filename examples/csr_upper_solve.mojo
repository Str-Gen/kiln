from datastructures import CSRMatrix, SparseEntry, csr_upper


def main() raises:
    var entries: List[SparseEntry] = [{0, 0, 2}, {0, 1, 1}, {1, 1, 3}]
    var matrix = CSRMatrix(2, 2, entries)
    var rhs: List[Float64] = [7, 9]
    print(csr_upper(matrix).solve(rhs))
