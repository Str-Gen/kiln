from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import CSRMatrix, SparseEntry, MatrixError, csr_upper
from csr_solve_model import system, planted


def test_reverse_substitution() raises:
    comptime for unit in [False, True]:
        for n in range(32):
            var a, packed = system[True, unit](n)
            var x, b = planted(packed)
            var view = csr_upper[unit](a)
            assert_equal(view.order(), n)
            assert_equal(view.solve(b), x)
            for i in range(n):
                b[i] = Float64(i + 1) / 7
            assert_equal(view.solve(b), packed.solve(b))


def test_order_of_contributions() raises:
    # First subtract the last column, then the second. Reversing
    # those operations would round away the residual of one.
    var e: List[SparseEntry] = [{0, 1, -1}, {0, 2, 1}]
    var a = CSRMatrix(3, 3, e)
    var rhs: List[Float64] = [1e32, 1, 1e32]
    assert_equal(csr_upper[True](a).solve(rhs)[0], Float64(1))


def test_pivot_and_triangle() raises:
    var e: List[SparseEntry] = [{0, 0, 1}, {1, 0, 3}, {1, 1, 1}]
    var a = CSRMatrix(2, 2, e)
    with assert_raises(error=MatrixError.invalid_shape()):
        _ = csr_upper[True](a)
    e = [{0, 0, 3}, {1, 2, -1}]
    var b = CSRMatrix(3, 3, e)
    with assert_raises(error=MatrixError.singular_pivot(1)):
        _ = csr_upper(b)
    with assert_raises(error=MatrixError.invalid_shape()):
        _ = csr_upper[True](b)
    var c = CSRMatrix(3, 3)
    var rhs: List[Float64] = [1, 2, 3]
    assert_equal(csr_upper[True](c).solve(rhs), rhs)


def test_update_overflow() raises:
    var e: List[SparseEntry] = [{0, 2, 2}]
    var a = CSRMatrix(3, 3, e)
    var rhs: List[Float64] = [0, 1, Float64.max_finite]
    with assert_raises(error=MatrixError.arithmetic_failure()):
        _ = csr_upper[True](a).solve(rhs)
    assert_equal(rhs[0], Float64(0))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
