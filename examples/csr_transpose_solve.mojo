from datastructures import CSRMatrix, SparseEntry, csr_lower


def main() raises:
    var e: List[SparseEntry] = [{0, 0, 2}, {1, 0, 1}, {1, 1, 3}]
    var a = CSRMatrix(2, 2, e)
    var lower = csr_lower(a)
    var b: List[Float64] = [7, 9]
    print(lower.solve_transpose(b))
