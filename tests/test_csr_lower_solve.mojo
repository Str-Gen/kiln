from std.testing import TestSuite, assert_equal, assert_raises
from std.math import inf
from datastructures import CSRMatrix, SparseEntry, MatrixError, csr_lower
from csr_solve_model import system, planted


def test_forward_substitution() raises:
    comptime for unit in [False, True]:
        for n in range(32):
            var a, packed = system[False, unit](n)
            var x, b = planted(packed)
            var saved = b.copy()
            var view = csr_lower[unit](a)
            assert_equal(view.order(), n)
            var got = view.solve(b)
            assert_equal(got, x)
            assert_equal(got, packed.solve(b))
            if n:
                got[0] += 3
            assert_equal(b, saved)
            for i in range(n):
                b[i] = Float64(i + 1) / 7
            assert_equal(view.solve(b), packed.solve(b))


def test_orientation_and_missing_pivots() raises:
    with assert_raises(error=MatrixError.invalid_shape()):
        _ = csr_lower(CSRMatrix(0, 1))
    with assert_raises(error=MatrixError.singular_pivot(0)):
        _ = csr_lower(CSRMatrix(3, 3))
    var e: List[SparseEntry] = [{0, 0, 1}, {0, 1, 1}, {1, 1, 1}]
    var a = CSRMatrix(2, 2, e)
    with assert_raises(error=MatrixError.invalid_shape()):
        _ = csr_lower(a)
    e = [{0, 0, 1}, {1, 0, 2}, {1, 1, -1}, {1, 1, 1}]
    var b = CSRMatrix(2, 2, e)
    with assert_raises(error=MatrixError.singular_pivot(1)):
        _ = csr_lower(b)
    var rhs: List[Float64] = [3, 5]
    assert_equal(csr_lower[True](b).solve(rhs)[1], Float64(-1))


def test_rhs_and_overflow() raises:
    var e: List[SparseEntry] = [{0, 0, 0.5}]
    var a = CSRMatrix(1, 1, e)
    with assert_raises(error=MatrixError.invalid_shape()):
        _ = csr_lower[True](a)
    var view = csr_lower(a)
    var rhs: List[Float64] = [inf[.float64](), 0]
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = view.solve(rhs)
    with assert_raises(error=MatrixError.nonfinite_input()):
        _ = view.solve(rhs[:1])
    rhs[0] = Float64.max_finite
    with assert_raises(error=MatrixError.arithmetic_failure()):
        _ = view.solve(rhs[:1])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
