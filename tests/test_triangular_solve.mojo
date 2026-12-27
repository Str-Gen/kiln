from std.testing import TestSuite, assert_equal, assert_raises
from std.math import inf
from datastructures import TriangularMatrix, MatrixError


def _check[u: Bool, d: Bool]() raises:
    for n in range(12):
        var a = TriangularMatrix[u, d](n)
        for i in range(n):
            for j in range(n):
                if i < j if u else i > j:
                    a.set(i, j, Float64((i + j) % 5 - 2) / 8)
                elif i == j and not d:
                    a.set(i, j, 2)
        for cols in range(12):
            var y = List[Float64]()
            for i in range(n * cols):
                y.append(Float64(i % 13 - 6))
            var b = List[Float64](length=n * cols, fill=0)
            for i in range(n):
                for j in range(n):
                    for k in range(cols):
                        b[i * cols + k] += a[i, j] * y[j * cols + k]
            comptime for w in [1, 2, 4, 8]:
                assert_equal(a.solve_many[w](b, cols), y)
            if cols == 1:
                assert_equal(a.solve(b), y)


def test_solution() raises:
    comptime for u in [False, True]:
        comptime for d in [False, True]:
            _check[u, d]()


def test_singular_and_overflow() raises:
    var a = TriangularMatrix[True, False](2)
    a.set(0, 0, 1)
    a.set(1, 1, -0.0)
    var b: List[Float64] = [1, 2]
    with assert_raises(error=MatrixError.singular_pivot(1)):
        _ = a.solve(b)
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = a.solve_many(b, Int.max)
    with assert_raises(error=MatrixError.invalid_shape()):
        _ = a.solve_many(b, -1)
    a.set(1, 1, 1e-320)
    with assert_raises(error=MatrixError.arithmetic_failure()):
        _ = a.solve(b)
    b[0] = inf[.float64]()
    with assert_raises(error=MatrixError.nonfinite_input()):
        _ = a.solve(b)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
