from std.collections import Span
from std.math import nan, inf
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    MatrixError,
    MatrixView,
    SymmetricMatrix,
    matmul_scalar,
)


def _compare[upper: Bool]() raises:
    for n in [0, 1, 2, 3, 4, 7, 8, 9, 15, 16, 17, 31, 33, 65, 129]:
        var a = SymmetricMatrix[upper](n)
        var data = List[Float64](length=n * n, fill=0)
        var x = List[Float64](capacity=n + 2)
        x.append(inf[DType.float64]())
        for i in range(n):
            x.append(Float64((i * 177) % 53 - 25) / 7)
            for j in range(i + 1):
                var v = Float64((i * 67 + j * 13) % 127 - 61) / 41
                a.set(i, j, v)
                data[i * n + j] = v
                data[j * n + i] = v
        x.append(nan[DType.float64]())
        var view = Span(x)[1 : n + 1]
        var expected = matmul_scalar(
            MatrixView(Span(data), n, n), MatrixView(view, n, 1)
        )
        assert_equal(a.matvec(view), expected)
        assert_equal(a.matvec[2](view), expected)
        assert_equal(a.matvec[4](view), expected)
        assert_equal(a.matvec[8](view), expected)
        for i in range(n):
            var sum = Float64(0)
            for j in range(n):
                sum = data[i * n + j].fma(view[j], sum)
            assert_equal(expected[i], sum)


def test_both_packed_orders() raises:
    _compare[False]()
    _compare[True]()


def test_off_diagonal_both_terms() raises:
    var a = SymmetricMatrix[True](17)
    var x = List[Float64](length=17, fill=0)
    x[0] = 7
    x[16] = 9
    a.set(16, 0, 4)
    var y = a.matvec[8](x)
    assert_equal(y[0], 36)
    assert_equal(y[16], 28)
    for i in range(1, 16):
        assert_equal(y[i], 0)


def test_bad_vector_and_overflow() raises:
    var a = SymmetricMatrix[False](9)
    var x = List[Float64](length=9, fill=2)
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = a.matvec(Span(x)[1:])
    x[0] = nan[DType.float64]()
    with assert_raises(error=MatrixError.nonfinite_input()):
        _ = a.matvec[4](x)
    x[0] = 1e308
    a.set(8, 0, 3)
    with assert_raises(error=MatrixError.arithmetic_failure()):
        _ = a.matvec[8](x)
    assert_equal(a[0, 8], 3)


def test_cancellation_keeps_column_order() raises:
    var x = List[Float64](length=33, fill=1)
    var a = SymmetricMatrix[False](33)
    var b = SymmetricMatrix[True](33)
    for i in range(33):
        a.set(i, 16, 1)
        b.set(i, 16, 1)
    a.set(16, 0, 1e30)
    a.set(16, 31, -1e30)
    b.set(16, 0, 1e30)
    b.set(16, 31, -1e30)
    assert_equal(a.matvec(x)[16], 1)
    assert_equal(a.matvec[8](x)[16], 1)
    assert_equal(b.matvec[4](x)[16], 1)
    assert_equal(b.matvec[8](x)[16], 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
