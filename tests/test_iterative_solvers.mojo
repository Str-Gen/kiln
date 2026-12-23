"""Independent dense models and sparse iteration diagnostics."""

from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from std.math import nan, inf, sqrt
from datastructures import (
    power_iteration,
    PowerEvidence,
    JacobiPreconditioner,
    gmres,
    LUFactorization,
    QRFactorization,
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


def test_gmres_nonsymmetric_systems() raises:
    for n in [0, 1, 2, 5, 11, 23]:
        var data = List[Float64](length=n * n, fill=0)
        var x = List[Float64]()
        var guess = List[Float64]()
        for i in range(n):
            data[i * n + i] = Float64(4 + i % 3)
            if i:
                data[i * n + i - 1] = 1
                data[(i - 1) * n + i] = -0.5
            if i >= 3:
                data[(i - 3) * n + i] = 0.25
            x.append(Float64((17 * i + 5) % 13 - 6))
            guess.append(Float64(i % 2))
        var b = _dense_product(data, n, x)
        var a = _sparse(data, n, n)
        var expected = LUFactorization(MatrixView(Span(data), n, n)).solve(b)
        var saved_b = b.copy()
        var saved_guess = guess.copy()
        for cycle in [1, 2, 5, Int.max]:
            var exact = gmres(a, b, x, restart=cycle, max_iterations=0)
            assert_equal(exact.status, IterationStatus.converged)
            assert_equal(exact.iterations(), 0)
            assert_equal(exact.solution, x)
            var solved = gmres(
                a,
                b,
                guess,
                restart=cycle,
                max_iterations=80,
                absolute_tolerance=1e-11,
                relative_tolerance=0,
            )
            assert_equal(solved.status, IterationStatus.converged)
            assert_true(solved.iterations() <= 80)
            assert_equal(len(solved.solution), n)
            for i in range(n):
                assert_true(abs(solved.solution[i] - expected[i]) < 1e-11)
            for k in range(solved.iterations() + 1):
                var prefix = gmres(
                    a,
                    b,
                    guess,
                    restart=cycle,
                    max_iterations=k,
                    absolute_tolerance=1e-11,
                    relative_tolerance=0,
                )
                assert_equal(prefix.iterations(), k)
                if k < solved.iterations():
                    assert_equal(prefix.status, IterationStatus.iteration_limit)
                var residual = _residual(data, b, prefix.solution)
                assert_true(abs(solved.residuals[k] - residual) < 1e-12)
                if k:
                    assert_true(residual <= solved.residuals[k - 1] + 1e-12)
            assert_true(solved.residuals[solved.iterations()] <= 1e-11)
        assert_equal(b, saved_b)
        assert_equal(guess, saved_guess)


def test_gmres_krylov_minimum_by_qr() raises:
    # Compare one cycle with projection on explicit powers of A.
    var data: List[Float64] = [2, 0, 0, 0, 1, 2, 0, 0, 0, 1, 2, 0, 0, 0, 1, 2]
    var a = _sparse(data, 4, 4)
    var b: List[Float64] = [1, 0, 0, 0]
    var zero = List[Float64](length=4, fill=0)
    var powers = List[List[Float64]]()
    powers.append(b.copy())
    for k in range(1, 5):
        var next_power = _dense_product(data, 4, powers[k - 1])
        powers.append(next_power^)
        var columns = List[Float64]()
        for i in range(4):
            for j in range(k):
                columns.append(powers[j + 1][i])
        var y = QRFactorization(MatrixView(Span(columns), 4, k)).least_squares(
            b
        )
        var result = gmres(a, b, zero, restart=4, max_iterations=k)
        assert_equal(result.iterations(), k)
        for i in range(4):
            var expected = Float64(0)
            for j in range(k):
                expected += powers[j][i] * y[j]
            assert_true(abs(result.solution[i] - expected) < 1e-12)


def test_gmres_breakdown_and_stagnation() raises:
    var rot: List[Float64] = [0, -1, 1, 0]
    var a = _sparse(rot, 2, 2)
    var b: List[Float64] = [1, 0]
    var g: List[Float64] = [0, 0]
    var stalled = gmres(a, b, g, restart=1, max_iterations=4)
    assert_equal(stalled.status, IterationStatus.stagnated)
    assert_equal(stalled.solution, g)
    assert_equal(stalled.iterations(), 1)
    var partial = gmres(a, b, g, restart=2, max_iterations=1)
    assert_equal(partial.status, IterationStatus.iteration_limit)
    assert_equal(partial.iterations(), 1)
    assert_equal(partial.residuals[1], Float64(1))
    var solved = gmres(a, b, g, restart=2, max_iterations=2)
    assert_equal(solved.status, IterationStatus.converged)
    assert_equal(solved.solution[0], Float64(0))
    assert_equal(solved.solution[1], Float64(-1))
    var failed = gmres(CSRMatrix(2, 2), b, g, restart=2, max_iterations=3)
    assert_equal(failed.status, IterationStatus.breakdown)
    assert_equal(failed.iterations(), 0)
    assert_equal(failed.solution, g)
    for restart in [-1, 0]:
        with assert_raises(error=IterationError.invalid_budget()):
            _ = gmres(a, b, b, restart=restart, max_iterations=0)
    with assert_raises(error=IterationError.invalid_budget()):
        _ = gmres(a, b, g, restart=1, max_iterations=-1)
    with assert_raises(error=IterationError.invalid_shape()):
        _ = gmres(a, b[:1], g, restart=1, max_iterations=3)
    with assert_raises(error=IterationError.invalid_tolerance()):
        _ = gmres(
            a,
            b,
            g,
            restart=2,
            max_iterations=2,
            relative_tolerance=nan[.float64](),
        )
    g[1] = inf[.float64]()
    with assert_raises(error=IterationError.nonfinite_input()):
        _ = gmres(a, b, g, restart=2, max_iterations=2)


def test_jacobi_diagonal_ownership_and_failures() raises:
    var entries: List[SparseEntry] = [
        SparseEntry(0, 0, 2),
        SparseEntry(1, 1, -4),
        SparseEntry(1, 0, 3),
    ]
    var a = CSRMatrix(2, 2, entries)
    var pre = JacobiPreconditioner(a)
    var v: List[Float64] = [6, 8]
    var saved = v.copy()
    var scaled = pre.apply(v)
    assert_equal(scaled[0], Float64(3))
    assert_equal(scaled[1], Float64(-2))
    assert_equal(v, saved)
    scaled[0] = 0
    assert_equal(pre.copy().apply(v)[0], Float64(3))
    assert_equal(JacobiPreconditioner().apply(v), v)
    var symmetric = CSRMatrix(2, 2, entries[:2])
    with assert_raises(error=IterationError.nonpositive_diagonal(1)):
        _ = conjugate_gradient(
            symmetric, v, v, max_iterations=0, preconditioner=pre
        )
    with assert_raises(error=IterationError.invalid_shape()):
        _ = pre.apply(v[:1])
    var neg = gmres(a, v, v, restart=2, max_iterations=5, preconditioner=pre)
    assert_equal(neg.status, IterationStatus.converged)
    assert_true(abs(neg.solution[0] - 3) < 1e-12)
    assert_true(abs(neg.solution[1] - 0.25) < 1e-12)
    entries.append(SparseEntry(1, 1, 4))
    a = CSRMatrix(2, 2, entries)
    with assert_raises(error=IterationError.zero_diagonal(1)):
        _ = JacobiPreconditioner(a)
    assert_equal(pre.apply(v)[1], Float64(-2))
    var empty = CSRMatrix(0, 0)
    var e = JacobiPreconditioner(empty)
    assert_equal(len(e.apply(v[:0])), 0)
    with assert_raises(error=IterationError.invalid_shape()):
        _ = gmres(a, v, v, restart=1, max_iterations=0, preconditioner=e)
    var rect = CSRMatrix(1, 0)
    with assert_raises(error=IterationError.invalid_shape()):
        _ = JacobiPreconditioner(rect)
    v[1] = nan[.float64]()
    with assert_raises(error=IterationError.nonfinite_input()):
        _ = pre.apply(v)
    var tiny: List[Float64] = [1e-310]
    var little = JacobiPreconditioner(_sparse(tiny, 1, 1))
    with assert_raises(error=IterationError.arithmetic_failure()):
        _ = little.apply(saved[:1])


def test_jacobi_unscaled_stop_and_lost_quotient() raises:
    var d: List[Float64] = [1e12]
    var a = _sparse(d, 1, 1)
    var pre = JacobiPreconditioner(a)
    var b: List[Float64] = [1]
    var g: List[Float64] = [0]
    # The scaled residual already meets the bound at the initial guess.
    # The required unscaled residual is still one.
    var result = gmres(
        a,
        b,
        g,
        restart=1,
        max_iterations=1,
        preconditioner=pre,
        absolute_tolerance=1e-8,
        relative_tolerance=0,
    )
    assert_equal(result.status, IterationStatus.converged)
    assert_equal(result.iterations(), 1)
    assert_equal(result.residuals[0], Float64(1))
    assert_true(result.residuals[1] <= 1e-8)
    b[0] = 1e-320
    with assert_raises(error=IterationError.arithmetic_failure()):
        _ = pre.apply(b)
    with assert_raises(error=IterationError.arithmetic_failure()):
        _ = gmres(a, b, g, restart=1, max_iterations=2, preconditioner=pre)
    var capped = conjugate_gradient(
        a, b, g, max_iterations=0, preconditioner=pre
    )
    assert_equal(capped.status, IterationStatus.iteration_limit)
    assert_equal(g[0], Float64(0))


def test_jacobi_first_step_and_left_scaling() raises:
    var data: List[Float64] = [4, 1, 0, 1, 8, 2, 0, 2, 16]
    var b: List[Float64] = [2, 3, 7]
    var zero = List[Float64](length=3, fill=0)
    var scaled = data.copy()
    var z = b.copy()
    for i in range(3):
        z[i] /= data[3 * i + i]
        for j in range(3):
            scaled[3 * i + j] /= data[3 * i + i]
    var a = _sparse(data, 3, 3)
    var pre = JacobiPreconditioner(a)
    assert_equal(pre.apply(b), z)
    var az = _dense_product(data, 3, z)
    var numerator = Float64(0)
    var denominator = Float64(0)
    for i in range(3):
        numerator += b[i] * z[i]
        denominator += az[i] * z[i]
    var one = conjugate_gradient(
        a, b, zero, max_iterations=1, preconditioner=pre
    )
    for i in range(3):
        assert_true(
            abs(one.solution[i] - z[i] * numerator / denominator) < 1e-14
        )
    var left = _sparse(scaled, 3, 3)
    for k in range(1, 4):
        var manual = gmres(left, z, zero, restart=3, max_iterations=k)
        var used = gmres(
            a, b, zero, restart=3, max_iterations=k, preconditioner=pre
        )
        for i in range(3):
            assert_true(abs(manual.solution[i] - used.solution[i]) < 1e-13)
        assert_true(
            abs(_residual(data, b, used.solution) - used.residuals[k]) < 1e-13
        )


def test_jacobi_changes_iteration_counts() raises:
    for n in [2, 4, 6]:
        var entries = List[SparseEntry]()
        var b = List[Float64]()
        var guess = List[Float64](length=n, fill=0)
        var d = Float64(1)
        for i in range(n):
            entries.append(SparseEntry(i, i, d))
            b.append(d)
            d *= 16
        var a = CSRMatrix(n, n, entries)
        var pre = JacobiPreconditioner(a)
        var cg = conjugate_gradient(
            a, b, guess, max_iterations=64, relative_tolerance=1e-12
        )
        var gm = gmres(
            a, b, guess, restart=n, max_iterations=64, relative_tolerance=1e-12
        )
        assert_true(cg.iterations() > 1)
        assert_true(gm.iterations() > 1)
        var pcg = conjugate_gradient(
            a,
            b,
            guess,
            max_iterations=64,
            relative_tolerance=1e-12,
            preconditioner=pre,
        )
        var pgm = gmres(
            a,
            b,
            guess,
            restart=n,
            max_iterations=64,
            relative_tolerance=1e-12,
            preconditioner=pre,
        )
        assert_equal(pcg.status, IterationStatus.converged)
        assert_equal(pgm.status, IterationStatus.converged)
        assert_equal(pcg.iterations(), 1)
        assert_equal(pgm.iterations(), 1)
        for i in range(n):
            assert_equal(pcg.solution[i], Float64(1))
            assert_true(abs(pgm.solution[i] - 1) < 1e-13)


def test_power_rotated_dominant_and_sign() raises:
    for top in [Float64(7), Float64(-7)]:
        for second in [Float64(0), Float64(2), Float64(-2)]:
            # u=(3,4)/5, A=second I + (top-second) uu^T.
            var gap = top - second
            var data: List[Float64] = [
                second + gap * 9 / 25,
                gap * 12 / 25,
                gap * 12 / 25,
                second + gap * 16 / 25,
            ]
            var a = _sparse(data, 2, 2)
            var guess: List[Float64] = [1, 0]
            var result = power_iteration(
                a, guess, max_iterations=60, relative_tolerance=1e-12
            )
            assert_equal(result.status, IterationStatus.converged)
            assert_equal(result.evidence, PowerEvidence.unverified)
            assert_true(abs(result.eigenvalue - top) < 1e-11)
            assert_true(
                abs(abs(3 * result.vector[0] + 4 * result.vector[1]) - 5)
                < 1e-12
            )
            for k in range(result.iterations() + 1):
                var part = power_iteration(
                    a, guess, max_iterations=k, relative_tolerance=1e-12
                )
                assert_equal(part.iterations(), k)
                var action = _dense_product(data, 2, part.vector)
                var r0 = action[0] - part.eigenvalue * part.vector[0]
                var r1 = action[1] - part.eigenvalue * part.vector[1]
                var norm = sqrt(r0 * r0 + r1 * r1)
                assert_true(abs(result.residuals[k] - norm) < 1e-13)
                assert_true(
                    abs(
                        part.vector[0] * part.vector[0]
                        + part.vector[1] * part.vector[1]
                        - 1
                    )
                    < 1e-14
                )
            assert_equal(guess[0], Float64(1))
            assert_true(result.residuals[result.iterations()] <= 8e-12)


def test_power_diagonal_and_ties() raises:
    var data: List[Float64] = [-8, 0, 0, 2]
    var g: List[Float64] = [1, 1]
    var a = _sparse(data, 2, 2)
    var result = power_iteration(
        a, g, max_iterations=64, relative_tolerance=1e-12
    )
    assert_equal(result.status, IterationStatus.converged)
    assert_true(abs(result.eigenvalue + 8) < 1e-11)
    assert_equal(result.evidence, PowerEvidence.unique_diagonal)
    g[1] = 0
    var exact = power_iteration(a, g, max_iterations=0)
    assert_equal(exact.status, IterationStatus.converged)
    assert_equal(exact.iterations(), 0)
    g[0] = 0
    g[1] = 1
    var missed = power_iteration(a, g, max_iterations=5)
    assert_equal(missed.status, IterationStatus.non_dominant)
    data[3] = -8
    var repeated = power_iteration(_sparse(data, 2, 2), g, max_iterations=2)
    assert_equal(repeated.evidence, PowerEvidence.tied_diagonal)
    data[3] = 8
    g[0] = 1
    var tie = power_iteration(_sparse(data, 2, 2), g, max_iterations=8)
    assert_equal(tie.evidence, PowerEvidence.tied_diagonal)
    assert_equal(tie.status, IterationStatus.ambiguous)
    var reflected: List[Float64] = [-4, -3, -3, 4]
    var cycle = power_iteration(_sparse(reflected, 2, 2), g, max_iterations=8)
    assert_equal(cycle.evidence, PowerEvidence.possible_cycle)
    assert_equal(cycle.status, IterationStatus.ambiguous)
    assert_true(cycle.residuals[cycle.iterations()] > 1)
    var close: List[Float64] = [1, 0, 0, 0.99999]
    var limited = power_iteration(
        _sparse(close, 2, 2), g, max_iterations=3, relative_tolerance=1e-12
    )
    assert_equal(limited.status, IterationStatus.iteration_limit)
    assert_equal(limited.iterations(), 3)
    var zero = power_iteration(CSRMatrix(2, 2), g, max_iterations=3)
    assert_equal(zero.evidence, PowerEvidence.tied_diagonal)
    assert_equal(zero.eigenvalue, Float64(0))


def test_power_extreme_start_and_rejections() raises:
    var single: List[Float64] = [-3]
    var a = _sparse(single, 1, 1)
    for value in [Float64(-1e-310), Float64(1e300)]:
        var g: List[Float64] = [value]
        var result = power_iteration(a, g, max_iterations=1)
        assert_equal(result.eigenvalue, Float64(-3))
        assert_equal(abs(result.vector[0]), Float64(1))
    var v: List[Float64] = [0]
    with assert_raises(error=IterationError.zero_initial()):
        _ = power_iteration(a, v, max_iterations=3)
    var empty = CSRMatrix(0, 0)
    with assert_raises(error=IterationError.invalid_shape()):
        _ = power_iteration(empty, v[:0], max_iterations=3)
    var rectangle = CSRMatrix(2, 1)
    with assert_raises(error=IterationError.invalid_shape()):
        _ = power_iteration(rectangle, v, max_iterations=3)
    v[0] = 1
    with assert_raises(error=IterationError.invalid_budget()):
        _ = power_iteration(a, v, max_iterations=-1)
    with assert_raises(error=IterationError.invalid_tolerance()):
        _ = power_iteration(a, v, max_iterations=3, relative_tolerance=-1)
    v[0] = nan[.float64]()
    with assert_raises(error=IterationError.nonfinite_input()):
        _ = power_iteration(a, v, max_iterations=3)


def test_power_extreme_norm_cycles_and_ownership() raises:
    var two: List[Float64] = [1, 0, 0, 1]
    var a = _sparse(two, 2, 2)
    var huge: List[Float64] = [1.6e308, -1.6e308]
    var tiny: List[Float64] = [1e-320, -1e-320]
    var wide = power_iteration(a, huge, max_iterations=1)
    var narrow = power_iteration(a, tiny, max_iterations=1)
    assert_equal(wide.status, IterationStatus.converged)
    assert_equal(wide.vector, narrow.vector)
    assert_true(abs(wide.vector[0] - sqrt(Float64(0.5))) < 1e-15)
    var copied = wide.copy()
    copied.vector[0] = 0
    copied.residuals[0] = 100
    assert_true(wide.vector[0] > 0)
    assert_true(wide.residuals[0] < 1e-15)
    assert_equal(huge[0], Float64(1.6e308))
    var rot: List[Float64] = [0, -1, 1, 0]
    var quarter = power_iteration(_sparse(rot, 2, 2), huge, max_iterations=3)
    assert_equal(quarter.status, IterationStatus.ambiguous)
    assert_equal(quarter.evidence, PowerEvidence.possible_cycle)
    assert_equal(quarter.iterations(), 2)
    # An explicitly loose tolerance can accept the initial direction.
    var accepted = power_iteration(
        _sparse(rot, 2, 2), huge, max_iterations=0, absolute_tolerance=2
    )
    assert_equal(accepted.status, IterationStatus.converged)
    assert_equal(accepted.iterations(), 0)
    var wide_op: List[Float64] = [1.6e308, -1.6e308, 0, 0]
    var large = _sparse(wide_op, 2, 2)
    with assert_raises(error=IterationError.arithmetic_failure()):
        _ = power_iteration(large, huge, max_iterations=2)
    with assert_raises(error=IterationError.invalid_tolerance()):
        _ = power_iteration(
            a, huge, max_iterations=2, absolute_tolerance=inf[.float64]()
        )
    with assert_raises(error=IterationError.invalid_budget()):
        _ = power_iteration(a, huge, max_iterations=Int.max)
    with assert_raises(error=IterationError.invalid_shape()):
        _ = power_iteration(a, huge[:1], max_iterations=3)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
