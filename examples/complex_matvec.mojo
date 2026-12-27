from std.complex import ComplexFloat64 as C
from datastructures import ComplexSparseEntry as E, ComplexCSRMatrix


def main() raises:
    var items: List[E] = [E(0, 0, C(1, 1)), E(1, 1, C(2, -1))]
    var a = ComplexCSRMatrix(2, 2, items)
    var x: List[C] = [C(1, -1), C(2)]
    print(a.matvec[4](x))
