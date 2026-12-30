from std.testing import TestSuite, assert_equal, assert_raises
from std.math import nan
from datastructures import (
    CSRMatrix,
    SparseEntry,
    MatrixError,
    csr_lower,
    csr_upper,
)
from csr_solve_model import system, planted


def compare[upper: Bool, unit: Bool](n: Int) raises:
    var a, packed = system[upper, unit](n)
    var x, b = planted(packed, transpose=True)
    var at = a.transpose()
    comptime if upper:
        var view = csr_upper[unit](a)
        assert_equal(view.solve_transpose(b), x)
        for i in range(n):
            b[i] = Float64(7 * i - 5) / 13
        assert_equal(view.solve_transpose(b), csr_lower[unit](at).solve(b))
    else:
        var view = csr_lower[unit](a)
        assert_equal(view.solve_transpose(b), x)
        for i in range(n):
            b[i] = Float64(7 * i - 5) / 13
        assert_equal(view.solve_transpose(b), csr_upper[unit](at).solve(b))


def test_scatter_matches_explicit_transpose() raises:
    for n in range(32):
        comptime for u in [False, True]:
            comptime for d in [False, True]:
                compare[u, d](n)


def test_scatter_order() raises:
    var e: List[SparseEntry] = [{1, 0, -1}, {2, 0, 1}]
    var a = CSRMatrix(3, 3, e)
    var rhs: List[Float64] = [1e32, 1, 1e32]
    var answer = csr_lower[True](a).solve_transpose(rhs)
    assert_equal(answer[0], Float64(1))
    assert_equal(rhs[0], Float64(1e32))


def test_validate_before_scatter() raises:
    var e: List[SparseEntry] = [{1, 0, 2}]
    var a = CSRMatrix(2, 2, e)
    var view = csr_lower[True](a)
    var b: List[Float64] = [nan[.float64](), Float64.max_finite]
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = view.solve_transpose(b[:1])
    with assert_raises(error=MatrixError.nonfinite_input()):
        _ = view.solve_transpose(b)
    b[0] = 0
    with assert_raises(error=MatrixError.arithmetic_failure()):
        _ = view.solve_transpose(b)
    assert_equal(b[0], Float64(0))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
