"""Independent dense models and sparse iteration diagnostics."""

from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from std.math import nan, inf, sqrt
from datastructures import (
    CSRMatrix,
    SparseEntry,
    IterationStatus,
    IterationError,
    CholeskyFactorization,
    MatrixView,
    csr_matvec,
    conjugate_gradient,
)


def _sparse(data: List[Float64], rows: Int, cols: Int) raises -> CSRMatrix:
    var entries = List[SparseEntry]()
    for i in range(rows):
        for j in range(cols):
            if data[i * cols + j]:
                entries.append(SparseEntry(i, j, data[i * cols + j]))
    return CSRMatrix(rows, cols, entries)


def _dense_product(
    data: List[Float64], rows: Int, x: List[Float64]
) -> List[Float64]:
    var y = List[Float64](length=rows, fill=0)
    for i in range(rows):
        for j in range(len(x)):
            y[i] += data[i * len(x) + j] * x[j]
    return y^


def _residual(
    data: List[Float64], b: List[Float64], x: List[Float64]
) -> Float64:
    var y = _dense_product(data, len(b), x)
    var ss = Float64(0)
    for i in range(len(b)):
        var d = y[i] - b[i]
        ss += d * d
    return sqrt(ss)


def test_csr_products() raises:
    for m in range(10):
        for n in range(11):
            var data = List[Float64](length=m * n, fill=0)
            var x = List[Float64]()
            for j in range(n):
                x.append(Float64(2 * j - 9))
                for i in range(m):
                    if i % 4 and (i * 3 + j * 7) % 5 < 3:
                        data[i * n + j] = Float64(i - 3 * j)
            var a = _sparse(data, m, n)
            assert_equal(csr_matvec(a, x), _dense_product(data, m, x))
            x.append(0)
            with assert_raises(error=IterationError.invalid_shape()):
                _ = csr_matvec(a, x)
    var bad: List[Float64] = [nan[.float64]()]
    var empty = CSRMatrix(0, 1)
    with assert_raises(error=IterationError.nonfinite_input()):
        _ = csr_matvec(empty, bad)
    var large: List[Float64] = [1e300]
    var scaled = _sparse(large, 1, 1)
    with assert_raises(error=IterationError.arithmetic_failure()):
        _ = csr_matvec(scaled, large)


def test_cg_dominant_and_residual_history() raises:
    for n in [0, 1, 2, 3, 5, 9, 17, 33]:
        # Strictly diagonally dominant, symmetric with positive diagonal.
        var data = List[Float64](length=n * n, fill=0)
        var x = List[Float64]()
        var guess = List[Float64]()
        for i in range(n):
            data[i * n + i] = Float64(5 + i % 3)
            for d in [1, 4]:
                if i >= d:
                    data[i * n + i - d] = -1 if d == 1 else 0.125
                    data[(i - d) * n + i] = data[i * n + i - d]
            x.append(Float64((17 * i + 5) % 13 - 6))
            guess.append(Float64(i % 2))
        var b = _dense_product(data, n, x)
        var a = _sparse(data, n, n)
        var expected = CholeskyFactorization(
            MatrixView(Span(data), n, n)
        ).solve(b)
        var saved_b = b.copy()
        var saved_guess = guess.copy()
        var solved = conjugate_gradient(
            a,
            b,
            guess,
            max_iterations=64,
            absolute_tolerance=1e-11,
            relative_tolerance=0,
        )
        assert_equal(solved.status, IterationStatus.converged)
        assert_true(solved.iterations() <= 64)
        assert_equal(len(solved.solution), n)
        assert_equal(b, saved_b)
        assert_equal(guess, saved_guess)
        for i in range(n):
            assert_true(abs(solved.solution[i] - expected[i]) < 1e-11)
        # Reconstruct each reported iterate from a capped run.
        for k in range(solved.iterations() + 1):
            var prefix = conjugate_gradient(
                a,
                b,
                guess,
                max_iterations=k,
                absolute_tolerance=1e-11,
                relative_tolerance=0,
            )
            assert_equal(prefix.iterations(), k)
            if k < solved.iterations():
                assert_equal(prefix.status, IterationStatus.iteration_limit)
            var residual = _residual(data, b, prefix.solution)
            assert_true(abs(solved.residuals[k] - residual) < 1e-12)
        assert_true(solved.residuals[len(solved.residuals) - 1] <= 1e-11)
        var exact = conjugate_gradient(a, b, x, max_iterations=0)
        assert_equal(exact.status, IterationStatus.converged)
        assert_equal(exact.iterations(), 0)
        assert_equal(exact.solution, x)
        if n > 0:
            exact.solution[0] += 1
            assert_equal(x[0], Float64(-1))


def test_cg_symmetry_all_three_row_patterns() raises:
    # Six independent off-diagonal weights from {-1,0,1}. A valid
    # pattern gives a strictly diagonally dominant positive matrix.
    var b: List[Float64] = [1, 2, 3]
    var g: List[Float64] = [0, 0, 0]
    var accepted = 0
    for code in range(729):
        var digits = code
        var data = List[Float64](length=9, fill=4)
        for i in range(3):
            for j in range(3):
                if i != j:
                    data[3 * i + j] = Float64(digits % 3 - 1)
                    digits //= 3
        var a = _sparse(data, 3, 3)
        if data[1] == data[3] and data[2] == data[6] and data[5] == data[7]:
            var result = conjugate_gradient(a, b, g, max_iterations=6)
            assert_equal(result.status, IterationStatus.converged)
            assert_true(_residual(data, b, result.solution) < 1e-12)
            accepted += 1
        else:
            with assert_raises(error=IterationError.asymmetric()):
                _ = conjugate_gradient(a, b, g, max_iterations=6)
    assert_equal(accepted, 27)


def test_cg_limits_and_curvature() raises:
    var d: List[Float64] = [2, 0, 0, -1]
    var a = _sparse(d, 2, 2)
    var b: List[Float64] = [0, 1]
    var g: List[Float64] = [0, 0]
    var result = conjugate_gradient(a, b, g, max_iterations=10)
    assert_equal(result.status, IterationStatus.nonpositive_curvature)
    assert_equal(result.iterations(), 0)
    assert_equal(result.solution, g)
    b[0] = 2
    result = conjugate_gradient(a, b, g, max_iterations=10)
    assert_equal(result.status, IterationStatus.nonpositive_curvature)
    assert_equal(result.iterations(), 1)
    assert_true(
        abs(
            result.residuals[len(result.residuals) - 1]
            - _residual(d, b, result.solution)
        )
        < 1e-14
    )
    result = conjugate_gradient(CSRMatrix(2, 2), b, g, max_iterations=1)
    assert_equal(result.status, IterationStatus.nonpositive_curvature)
    var tiny: List[Float64] = [1e-280, 0]
    result = conjugate_gradient(a, tiny, g, max_iterations=2)
    assert_equal(result.status, IterationStatus.breakdown)
    assert_equal(result.iterations(), 0)
    result = conjugate_gradient(a, b, g, max_iterations=0, relative_tolerance=1)
    assert_equal(result.status, IterationStatus.converged)


def test_cg_finite_precision_stops() raises:
    # A nullspace component leaves both updates smaller than half an ulp.
    var data: List[Float64] = [1, -1, -1, 1]
    var a = _sparse(data, 2, 2)
    var b: List[Float64] = [1, -1]
    var g: List[Float64] = [1e16, 1e16]
    var result = conjugate_gradient(a, b, g, max_iterations=5)
    assert_equal(result.status, IterationStatus.stagnated)
    assert_equal(result.iterations(), 1)
    assert_equal(result.solution, g)
    assert_equal(result.residuals[0], result.residuals[1])
    var large: List[Float64] = [1e300, 0]
    result = conjugate_gradient(a, large, g, max_iterations=5)
    assert_equal(result.status, IterationStatus.breakdown)
    assert_equal(result.iterations(), 0)
    with assert_raises(error=IterationError.arithmetic_failure()):
        _ = conjugate_gradient(
            a, large, g, max_iterations=1, relative_tolerance=1e20
        )
    assert_equal(g[0], Float64(1e16))


def test_cg_rejections_and_rollback() raises:
    var b: List[Float64] = [1, 2]
    var g: List[Float64] = [0, 0]
    var a = CSRMatrix(2, 2)
    var nonsquare = CSRMatrix(2, 1)
    with assert_raises(error=IterationError.invalid_shape()):
        _ = conjugate_gradient(nonsquare, b, g, max_iterations=3)
    with assert_raises(error=IterationError.invalid_shape()):
        _ = conjugate_gradient(a, b[:1], g, max_iterations=3)
    with assert_raises(error=IterationError.invalid_shape()):
        _ = conjugate_gradient(a, b, g[:1], max_iterations=3)
    for limit in [-1, Int.max]:
        with assert_raises(error=IterationError.invalid_budget()):
            _ = conjugate_gradient(a, b, g, max_iterations=limit)
    for t in [Float64(-1), nan[.float64](), inf[.float64]()]:
        with assert_raises(error=IterationError.invalid_tolerance()):
            _ = conjugate_gradient(
                a, b, g, max_iterations=1, absolute_tolerance=t
            )
        with assert_raises(error=IterationError.invalid_tolerance()):
            _ = conjugate_gradient(
                a, b, g, max_iterations=1, relative_tolerance=t
            )
    var data: List[Float64] = [1, 2, 0, 1]
    for v in [Float64(0), Float64(3)]:
        data[2] = v
        var asymmetric = _sparse(data, 2, 2)
        with assert_raises(error=IterationError.asymmetric()):
            _ = conjugate_gradient(asymmetric, b, g, max_iterations=0)
    b[0] = inf[.float64]()
    with assert_raises(error=IterationError.nonfinite_input()):
        _ = conjugate_gradient(a, b, g, max_iterations=3)
    with assert_raises(error=IterationError.nonfinite_input()):
        _ = conjugate_gradient(a, g, b, max_iterations=3)
    assert_equal(g[0], Float64(0))
    assert_equal(b[1], Float64(2))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
