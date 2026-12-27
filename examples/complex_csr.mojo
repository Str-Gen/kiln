from std.complex import ComplexFloat64 as C
from datastructures import ComplexSparseEntry as E, ComplexCSRMatrix


def main() raises:
    var items: List[E] = [E(1, 2, C(1, 4)), E(1, 2, C(-1, 1))]
    var a = ComplexCSRMatrix(2, 3, items)
    print(a.nnz(), a[1, 2])
