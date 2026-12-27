from std.math import nan, inf
from std.complex import ComplexFloat64 as C
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import MatrixError, HermitianMatrix


def _check[upper: Bool]() raises:
    for n in [0, 1, 2, 3, 8, 17, 65]:
        var a = HermitianMatrix[upper](n)
        var values = List[C](length=n * n, fill=C(0))
        assert_equal(a.rows(), n)
        assert_equal(a.cols(), n)
        assert_equal(a.stored_count(), n * (n + 1) // 2)
        for i in range(n):
            for j in range(n):
                var v = C(Float64(i * 57 + j), Float64(i - j))
                a.set(i, j, v)
                values[i * n + j] = v
                values[j * n + i] = v.conj()
                assert_equal(a[j, i].re, v.re)
                assert_equal(a[j, i].im, -v.im)
        var dense = a.to_dense()
        var pos = 0
        for i in range(n):
            for j in range(n):
                var v = values[n * i + j]
                assert_equal(dense[n * i + j].re, v.re)
                assert_equal(dense[n * i + j].im, v.im)
                if i == j or ((i < j) == upper):
                    assert_equal(a.values()[pos].re, v.re)
                    assert_equal(a.values()[pos].im, v.im)
                    pos += 1
        var copy = HermitianMatrix[upper](n, a.values())
        if n > 1:
            a.set(0, 1, C(2, 3))
            assert_equal(copy[0, 1].im, values[1].im)
            assert_equal(copy[0, 1].re, values[1].re)


def test_standard_complex_and_dense_model() raises:
    _check[True]()
    _check[False]()


def test_bad_diagonal_and_packed_input() raises:
    var a = HermitianMatrix[True](3)
    a.set(1, 1, C(4, -0.0))
    with assert_raises(error=MatrixError.asymmetric()):
        a.set(1, 1, C(3, 1e-300))
    assert_equal(a[1, 1].re, 4)
    assert_equal(a[1, 1].im, 0)
    with assert_raises(error=MatrixError.index_out_of_bounds()):
        a.set(1, -1, C(1))
    with assert_raises(error=MatrixError.index_out_of_bounds()):
        _ = a[3, 0]
    for v in [C(inf[DType.float64]()), C(0, nan[DType.float64]())]:
        with assert_raises(error=MatrixError.nonfinite_input()):
            a.set(2, 1, v)
    var bad: List[C] = [C(1), C(1, 2), C(0, 1)]
    with assert_raises(error=MatrixError.asymmetric()):
        _ = HermitianMatrix[True](2, bad)
    with assert_raises(error=MatrixError.storage_bounds()):
        _ = HermitianMatrix[False](3, bad)
    with assert_raises(error=MatrixError.invalid_shape()):
        _ = HermitianMatrix[True](Int.max)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
