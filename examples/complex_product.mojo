from std.complex import ComplexFloat64 as C
from datastructures import ComplexSparseEntry as E, ComplexCSRMatrix


def main() raises:
    var entries: List[E] = [E(0, 1, C(0, 1)), E(1, 0, C(0, -1))]
    var a = ComplexCSRMatrix(2, 2, entries)
    var square = a.matmul(a)
    print(square[0, 0], square[1, 1])
