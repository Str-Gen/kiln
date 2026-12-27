from std.collections import Span
from std.math import nan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import MultiArray, TensorError, tensor_times_vector


def _check[w: Int]() raises:
    var a = MultiArray[Float64, 3](
        [7, 5, 39], fill=nan[DType.float64](), padding=4
    )
    for i in range(7):
        for j in range(5):
            for k in range(39):
                a[i, j, k] = Float64(i * 103 - j * 41 + k) / 13
    var t = a.view().slice([1, 0, 1], [3, 5, 19], [2, 1, 2]).permuted([1, 0, 2])
    var vector: List[Float64] = [
        nan[DType.float64](),
        1,
        -3,
        9,
        nan[DType.float64](),
    ]
    var x = Span(vector)[1:4]
    var y = tensor_times_vector[w](t, 1, x)
    assert_equal(y.extent(0), 5)
    assert_equal(y.extent(1), 19)
    for i in range(5):
        for j in range(19):
            var total = Float64(0)
            for k in range(3):
                total = a[1 + 2 * k, i, 1 + 2 * j].fma(x[k], total)
            assert_equal(y[i, j], total)
    var ones = List[Float64](length=19, fill=1)
    var z = tensor_times_vector[w](t, 2, ones)
    for i in range(5):
        for j in range(3):
            var total = Float64(0)
            for k in range(19):
                total += t[i, j, k]
            assert_equal(z[i, j], total)


def test_axes_slices_and_offset_vectors() raises:
    _check[1]()
    _check[2]()
    _check[4]()
    _check[8]()
    _check[16]()


def test_scalar_and_empty_contractions() raises:
    var v = MultiArray[Float64, 1]([7], fill=2)
    var y = tensor_times_vector(v.view(), 0, v.storage())
    assert_equal(len(y), 1)
    assert_equal(y[0], 28)
    var a = MultiArray[Float64, 3]([2, 0, 3], fill=3)
    var empty = List[Float64]()
    var z = tensor_times_vector[4](a.view(), 1, empty)
    assert_equal(len(z), 6)
    for x in z.storage():
        assert_equal(x, 0)


def test_bad_axes_and_values() raises:
    var t = MultiArray[Float64, 2]([2, 2], fill=1)
    var v: List[Float64] = [1, nan[DType.float64]()]
    for axis in [-1, 2, 4]:
        with assert_raises(error=TensorError.invalid_axis):
            _ = tensor_times_vector(t.view(), axis, v)
    with assert_raises(error=TensorError.incompatible_shapes):
        _ = tensor_times_vector(t.view(), 0, Span(v)[1:])
    with assert_raises(error=TensorError.nonfinite_input):
        _ = tensor_times_vector(t.view(), 0, v)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
