from std.collections import Span
from std.math import nan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    MatrixView,
    MultiArray,
    TensorError,
    tensor_times_matrix,
    matmul_scalar,
)


def _check[w: Int]() raises:
    var a = MultiArray[Float64, 3]([3, 4, 19], fill=0, padding=2)
    for i in range(len(a.storage())):
        a.storage()[i] = Float64(i - 24) / 11
    var data = List[Float64](length=128, fill=nan[DType.float64]())
    var m = MatrixView(
        Span(data), 17, 4, offset=125, row_stride=-7, col_stride=-1
    )
    for i in range(17):
        for j in range(4):
            m[i, j] = Float64(i - 5 * j) / 23
    var b = tensor_times_matrix[w](a.view(), 1, m)
    assert_equal(b.extent(0), 3)
    assert_equal(b.extent(1), 17)
    assert_equal(b.extent(2), 19)
    var c = tensor_times_matrix[w](a.view().permuted([0, 2, 1]), 2, m)
    for i in range(3):
        for j in range(17):
            for p in range(19):
                var v = Float64(0)
                for k in range(4):
                    v = a[i, k, p].fma(m[j, k], v)
                assert_equal(b[i, j, p], v)
                assert_equal(c[i, p, j], v)


def test_rectangular_and_reverse_strides() raises:
    _check[1]()
    _check[2]()
    _check[4]()
    _check[8]()
    _check[16]()


def test_identity_and_first_mode() raises:
    var a = MultiArray[Float64, 2]([11, 17], fill=0)
    var m = MultiArray[Float64, 2]([11, 11], fill=0)
    for i in range(11):
        m[i, i] = 1
        for j in range(17):
            a[i, j] = Float64(61 * i - j)
    var first = tensor_times_matrix[8](a.view(), 0, m.view().matrix())
    for i in range(len(a)):
        assert_equal(first.storage()[i], a.storage()[i])
    m[3, 5] = 7
    var y = tensor_times_matrix(a.view(), 0, m.view().matrix())
    var expected = matmul_scalar(m.view().matrix(), a.view().matrix())
    for i in range(len(expected)):
        assert_equal(y.storage()[i], expected[i])


def test_empty_and_mismatched() raises:
    var a = MultiArray[Float64, 2]([0, 7], fill=0)
    var m = MultiArray[Float64, 2]([4, 0], fill=0)
    var map = m.view().matrix()
    var outp = tensor_times_matrix(a.view(), 0, map)
    assert_equal(len(outp), 28)
    for value in outp.storage():
        assert_equal(value, 0)
    with assert_raises(error=TensorError.incompatible_shapes):
        _ = tensor_times_matrix(a.view(), 1, map)
    with assert_raises(error=TensorError.invalid_axis):
        _ = tensor_times_matrix(a.view(), -1, map)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
