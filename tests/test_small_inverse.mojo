from std.math import inf, nan
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    ArrayMatrixView,
    StaticMatrixView,
    MatrixView,
    LUFactorization,
    small_inverse,
)


def _check[n: Int](data: Array[Float64, n * n]) raises:
    var inv = small_inverse(StaticMatrixView[n, n](data))
    for i in range(n):
        for j in range(n):
            var l = Float64(0)
            var r = Float64(0)
            for k in range(n):
                l += data[i * n + k] * inv[k][j]
                r += inv[i][k] * data[k * n + j]
            var want = Float64(i == j)
            assert_true(abs(l - want) <= 1e-12)
            assert_true(abs(r - want) <= 1e-12)
    var factor = LUFactorization(MatrixView(Span(data), n, n))
    for j in range(n):
        var rhs = Array[Float64, n](fill=0)
        rhs[j] = 1
        var column = factor.solve(rhs)
        for i in range(n):
            assert_true(abs(inv[i][j] - column[i]) <= 1e-12)


def test_known() raises:
    var data: Array[Float64, 4] = [4, 7, 2, 6]
    var inv = small_inverse(StaticMatrixView[2, 2](data))
    assert_true(abs(inv[0][0] - 0.6) < 1e-14)
    assert_true(abs(inv[0][1] + 0.7) < 1e-14)
    assert_true(abs(inv[1][0] + 0.2) < 1e-14)
    assert_true(abs(inv[1][1] - 0.4) < 1e-14)
    _check[2](data)
    var single: Array[Float64, 1] = [4]
    assert_equal(
        small_inverse(StaticMatrixView[1, 1](single))[0][0], Float64(0.25)
    )
    var scaled: Array[Float64, 4] = [1e-200, 0, 0, 1e200]
    var scaled_inverse = small_inverse(StaticMatrixView[2, 2](scaled))
    assert_true(abs(scaled_inverse[0][0] * scaled[0] - 1) <= 1e-15)
    assert_true(abs(scaled_inverse[1][1] * scaled[3] - 1) <= 1e-15)
    var permutation: Array[Float64, 9] = [0, 0, 1, 1, 0, 0, 0, 1, 0]
    _check[3](permutation)
    for seed in range(32):
        var m = Array[Float64, 16](
            fill_with=lambda (i: Int) {imm seed}: Float64(
                (seed * (i + 3) + i * i * 7) % 7 - 3
            )
        )
        for i in range(4):
            m[4 * i + i] += 16
        _check[4](m)


def test_failures() raises:
    var singular: Array[Float64, 4] = [1, 2, 2, 4]
    with assert_raises():
        _ = small_inverse(StaticMatrixView[2, 2](singular))
    var near: Array[Float64, 4] = [1, 1, 1, 1.0000000000000002]
    with assert_raises():
        _ = small_inverse(
            StaticMatrixView[2, 2](near), relative_pivot_tolerance=1e-12
        )
    var finite: Array[Float64, 4] = [1, 0, 0, 1]
    with assert_raises():
        _ = small_inverse(
            StaticMatrixView[2, 2](finite), relative_pivot_tolerance=-1
        )
    with assert_raises():
        _ = small_inverse(
            StaticMatrixView[2, 2](finite), relative_pivot_tolerance=1
        )
    with assert_raises():
        _ = small_inverse(
            StaticMatrixView[2, 2](finite),
            relative_pivot_tolerance=nan[.float64](),
        )
    finite[0] = inf[.float64]()
    with assert_raises():
        _ = small_inverse(StaticMatrixView[2, 2](finite))
    finite[0] = nan[.float64]()
    with assert_raises():
        _ = small_inverse(StaticMatrixView[2, 2](finite))
    var tiny: Array[Float64, 1] = [1e-320]
    with assert_raises():
        _ = small_inverse(StaticMatrixView[1, 1](tiny))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
