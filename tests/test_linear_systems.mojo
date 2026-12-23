"""Matrix reconstructions and independent residual checks."""

from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import nan, inf
from datastructures import (
    tridiagonal_solve,
    QRFactorization,
    CholeskyFactorization,
    MatrixView,
    MatrixError,
    LUFactorization,
)


def test_cholesky_reconstruct_and_solve() raises:
    for n in [0, 1, 2, 3, 7, 17, 33]:
        var l = List[Float64](length=n * n, fill=0)
        var a = List[Float64](length=n * n, fill=0)
        var rhs = List[Float64](length=n, fill=0)
        for i in range(n):
            l[i * n + i] = 2
            for j in range(i):
                l[i * n + j] = Float64((17 * i + 5 * j) % 7 - 3) / 32
        for i in range(n):
            for j in range(n):
                for k in range(n):
                    a[i * n + j] += l[i * n + k] * l[j * n + k]
                rhs[i] += a[i * n + j] * Float64(j - 3)
        var saved = a.copy()
        var factor = CholeskyFactorization(MatrixView(Span(a), n, n))
        assert_equal(len(factor), n)
        assert_equal(a, saved)
        assert_equal(factor.lower(), l)
        var lu = LUFactorization(MatrixView(Span(a), n, n))
        a.clear()
        var solved = factor.solve(rhs)
        var other = lu.solve(rhs)
        assert_equal(len(solved), n)
        for i in range(n):
            assert_equal(solved[i], Float64(i - 3))
            assert_true(abs(other[i] - solved[i]) < 1e-12)
        var copy = factor.copy()
        assert_equal(solved, copy.solve(rhs))


def test_cholesky_pivots_and_shape() raises:
    var a: List[Float64] = [1, 2, 2, 1]
    with assert_raises(error=MatrixError.nonpositive_pivot(1)):
        _ = CholeskyFactorization(MatrixView(Span(a), 2, 2))
    a[0] = -1
    with assert_raises(error=MatrixError.nonpositive_pivot(0)):
        _ = CholeskyFactorization(MatrixView(Span(a), 2, 2))
    a[0] = 4
    with assert_raises(error=MatrixError.nonpositive_pivot(1)):
        _ = CholeskyFactorization(MatrixView(Span(a), 2, 2))
    a[1] = 0
    with assert_raises(error=MatrixError.asymmetric()):
        _ = CholeskyFactorization(MatrixView(Span(a), 2, 2))
    a[1] = nan[.float64]()
    with assert_raises(error=MatrixError.nonfinite_input()):
        _ = CholeskyFactorization(MatrixView(Span(a), 2, 2))
    with assert_raises(error=MatrixError.invalid_shape()):
        _ = CholeskyFactorization(MatrixView(Span(a), 1, 3))
    a[1] = 2
    a[3] = 3
    var factor = CholeskyFactorization(
        MatrixView(Span(a), 2, 2, offset=3, row_stride=-2, col_stride=-1)
    )
    var rhs: List[Float64] = [5]
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = factor.solve(rhs)
    rhs.append(inf[.float64]())
    with assert_raises(error=MatrixError.nonfinite_input()):
        _ = factor.solve(rhs)
    rhs[1] = 6
    var x = factor.solve(rhs)
    assert_true(abs(x[0] - 1) < 1e-14 and abs(x[1] - 1) < 1e-14)


def _verify_qr(a: List[Float64], m: Int, n: Int) raises:
    var saved = a.copy()
    var qr = QRFactorization(MatrixView(Span(a), m, n))
    assert_equal(a, saved)
    assert_equal(qr.rows(), m)
    assert_equal(qr.cols(), n)
    var r = qr.upper()
    assert_equal(len(r), n * n)
    for j in range(m):
        var e = List[Float64](length=m, fill=0)
        e[j] = 1
        var check = qr.apply_qt(qr.apply_q(e))
        for i in range(m):
            assert_true(abs(check[i] - e[i]) < 5e-14)
    for j in range(n):
        var col = List[Float64](length=m, fill=0)
        for i in range(n):
            col[i] = r[i * n + j]
            if j < i:
                assert_equal(col[i], Float64(0))
        var result = qr.apply_q(col)
        for i in range(m):
            assert_true(abs(result[i] - a[i * n + j]) < 2e-12)


def test_qr_reconstruction_and_orthogonality() raises:
    for m in [0, 1, 7, 32]:
        for n in range(min(m, 8) + 1):
            var a = List[Float64]()
            for i in range(m):
                for j in range(n):
                    a.append(Float64((17 * i + 31 * j + i * j) % 23 - 11))
            _verify_qr(a, m, n)
    var near: List[Float64] = [1, 1, 2, 2, 3, 3, 4, 4 + 1e-10]
    _verify_qr(near, 4, 2)
    var q = QRFactorization(MatrixView(Span(near), 4, 2))
    assert_equal(q.first_small_diagonal(), -1)
    var t = QRFactorization(
        MatrixView(Span(near), 4, 2), tolerance=Float64(1e-8)
    )
    assert_equal(t.first_small_diagonal(), 1)
    near[7] = 4
    var singular = QRFactorization(MatrixView(Span(near), 4, 2))
    assert_equal(singular.first_small_diagonal(), 1)
    _verify_qr(near, 4, 2)


def test_qr_breakdown_and_scale() raises:
    var a: List[Float64] = [0, 0, 0, 0]
    var q = QRFactorization(MatrixView(Span(a), 2, 2))
    assert_equal(q.first_small_diagonal(), 0)
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = q.apply_q(a)
    with assert_raises(error=MatrixError.invalid_shape()):
        _ = QRFactorization(MatrixView(Span(a), 1, 4))
    with assert_raises(error=MatrixError.invalid_tolerance()):
        _ = QRFactorization(MatrixView(Span(a), 2, 2), tolerance=Float64(-1))
    a[0] = nan[.float64]()
    with assert_raises(error=MatrixError.nonfinite_input()):
        _ = QRFactorization(MatrixView(Span(a), 2, 2))
    for scale in [Float64(1e-250), Float64(1e250)]:
        a[0] = 3 * scale
        a[1] = 4 * scale
        var f = QRFactorization(MatrixView(Span(a), 2, 1))
        assert_true(abs(f.upper()[0] / scale + 5) < 1e-14)
    a[0] = 1.7e308
    a[1] = 1.7e308
    with assert_raises(error=MatrixError.arithmetic_failure()):
        _ = QRFactorization(MatrixView(Span(a), 2, 1))


def test_qr_projection_and_reuse() raises:
    for n in [2, 3, 7, 17, 64]:
        var a = List[Float64]()
        var y = List[Float64]()
        var sx = 0
        var sy = 0
        var xx = 0
        var xy = 0
        for i in range(n):
            var x = i - 5
            var b = 3 * x - 7 + (i * 11) % 5
            a.append(1)
            a.append(Float64(x))
            y.append(Float64(b))
            sx += x
            sy += b
            xx += x * x
            xy += x * b
        var q = QRFactorization(MatrixView(Span(a), n, 2))
        var d = Float64(n * xx - sx * sx)
        var slope = Float64(n * xy - sx * sy) / d
        var intercept = Float64(sy * xx - sx * xy) / d
        var saved = y.copy()
        var fit = q.least_squares(y)
        assert_equal(y, saved)
        assert_true(abs(fit[0] - intercept) < 1e-12)
        assert_true(abs(fit[1] - slope) < 1e-12)
        var s = Float64(0)
        var t = Float64(0)
        for i in range(n):
            var x = a[2 * i + 1]
            var r = y[i] - fit[0] - x * fit[1]
            s += r
            t += x * r
            y[i] = 3 - 0.25 * x
        assert_true(abs(s) < 1e-10 and abs(t) < 1e-8)
        var exact = q.least_squares(y)
        assert_true(abs(exact[0] - 3) < 1e-12)
        assert_true(abs(exact[1] + 0.25) < 1e-12)
        assert_equal(q.least_squares(saved), fit)


def test_qr_solve_failures() raises:
    var a: List[Float64] = [1, 2, 2, 4, 3, 6]
    var rhs: List[Float64] = [1, 2, 3]
    var rank = QRFactorization(MatrixView(Span(a), 3, 2))
    with assert_raises(error=MatrixError.unstable_pivot(1)):
        _ = rank.least_squares(rhs)
    var zero = QRFactorization(MatrixView(Span(a), 3, 0))
    assert_equal(len(zero.least_squares(rhs)), 0)
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = zero.least_squares(a)
    rhs[0] = nan[.float64]()
    with assert_raises(error=MatrixError.nonfinite_input()):
        _ = zero.least_squares(rhs)
    var tall: List[Float64] = [1, 0, 0, 1, 1, 1]
    var y: List[Float64] = [1, 2, 6]
    var q = QRFactorization(MatrixView(Span(tall), 3, 2))
    var fit = q.least_squares(y)
    assert_true(abs(fit[0] - 2) < 1e-14)
    assert_true(abs(fit[1] - 3) < 1e-14)


def test_tridiagonal_dense_and_residuals() raises:
    for n in [0, 1, 2, 7, 17, 65]:
        var a = List[Float64](length=n * n, fill=0)
        var l = List[Float64]()
        var d = List[Float64]()
        var u = List[Float64]()
        var b = List[Float64]()
        for i in range(n):
            d.append(Float64(4 + i % 3))
            a[i * n + i] = d[i]
            b.append(Float64((17 * i) % 23 - 9))
            if i:
                l.append(-1)
                u.append(0.5)
                a[i * n + i - 1] = -1
                a[(i - 1) * n + i] = 0.5
        var saved = b.copy()
        var before = d.copy()
        var x = tridiagonal_solve(l, d, u, b)
        assert_equal(b, saved)
        assert_equal(d, before)
        var ref_x = LUFactorization(MatrixView(Span(a), n, n)).solve(b)
        for i in range(n):
            assert_true(abs(x[i] - ref_x[i]) < 1e-13)
            var residual = -b[i]
            for j in range(n):
                residual += a[i * n + j] * x[j]
            assert_true(abs(residual) < 1e-13)


def test_tridiagonal_pivot_rollback() raises:
    var e: List[Float64] = [1]
    var d: List[Float64] = [0, 1]
    var b: List[Float64] = [2, 3]
    with assert_raises(error=MatrixError.singular_pivot(0)):
        _ = tridiagonal_solve(e, d, e, b)
    d[0] = 1
    with assert_raises(error=MatrixError.singular_pivot(1)):
        _ = tridiagonal_solve(e, d, e, b)
    assert_equal(b[1], Float64(3))
    assert_equal(d[1], Float64(1))
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = tridiagonal_solve(d, d, e, b)
    e[0] = inf[.float64]()
    with assert_raises(error=MatrixError.nonfinite_input()):
        _ = tridiagonal_solve(e, d, e, b)
    e[0] = 1
    d[0] = 1e-310
    with assert_raises(error=MatrixError.arithmetic_failure()):
        _ = tridiagonal_solve(e, d, e, b)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
