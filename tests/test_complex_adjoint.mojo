from std.complex import ComplexFloat64 as C
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    ComplexSparseEntry as E,
    ComplexCSRMatrix as A,
    MatrixError,
)


def test_duality() raises:
    for m in range(9):
        for n in range(12):
            var entries = List[E]()
            var x = List[C]()
            var y = List[C]()
            for i in range(m):
                y.append(C(Float64(i), -1))
                for j in range(n):
                    if (i + j) % 3:
                        entries.append(E(i, j, C(Float64(i - j), Float64(j))))
            for j in range(n):
                x.append(C(2, Float64(j)))
            var a = A(m, n, entries)
            var ax = a.matvec[4](x)
            var ay = a.adjoint_matvec(y)
            var left = C(0)
            var right = C(0)
            for i in range(m):
                left = left + ax[i].conj() * y[i]
            for j in range(n):
                right = right + x[j].conj() * ay[j]
            assert_equal(left, right)


def test_huge_empty_axis() raises:
    var a = A(0, Int.max)
    var x = List[C]()
    with assert_raises(error=MatrixError.storage_bounds()):
        _ = a.adjoint_matvec(x)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
