from std.complex import ComplexFloat64 as C
from datastructures import ComplexSparseEntry as E, ComplexCSRMatrix


def main() raises:
    var items: List[E] = [E(0, 1, C(2, 3))]
    var a = ComplexCSRMatrix(1, 2, items)
    var x: List[C] = [C(1)]
    print(a.adjoint_matvec(x))
