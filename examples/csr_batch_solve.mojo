from datastructures import CSRMatrix, SparseEntry, csr_lower


def main() raises:
    var entries: List[SparseEntry] = [{1, 0, 2}]
    var a = CSRMatrix(2, 2, entries)
    var b: List[Float64] = [1, 2, 3, 4, 5, 4, 5, 6, 7, 8]
    print(csr_lower[True](a).solve_many[4](b, 5))
