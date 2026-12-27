from std.complex import ComplexFloat64 as C
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    ComplexSparseEntry as E,
    ComplexCSRMatrix as A,
    MatrixError,
)
from std.math import nan


def test_separate_products() raises:
    for n in range(32):
        var items = List[E]()
        var x = List[C]()
        var re = Float64(0)
        var im = Float64(0)
        for j in range(n):
            var a = Float64(j - 3)
            var b = Float64(j % 7)
            var c = Float64(j % 3 - 1)
            var d = Float64(j % 5)
            items.append(E(0, j, C(a, b)))
            x.append(C(c, d))
            re += a * c - b * d
            im += a * d + b * c
        var mat = A(2, n, items)
        comptime for w in [1, 2, 4, 8]:
            var y = mat.matvec[w](x)
            assert_equal(y[0], C(re, im))
            assert_equal(y[1], C(0))


def test_failure() raises:
    var items: List[E] = [E(0, 0, C(Float64.max_finite))]
    var a = A(1, 1, items)
    var x: List[C] = [C(2)]
    with assert_raises(error=MatrixError.arithmetic_failure()):
        _ = a.matvec(x)
    x[0] = C(0, nan[.float64]())
    with assert_raises(error=MatrixError.nonfinite_input()):
        _ = a.matvec(x)
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = a.matvec(x[:0])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
