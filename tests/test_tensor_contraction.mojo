from std.math import inf
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import MultiArray, TensorError, tensor_contract


def _pair[w: Int]() raises:
    var a = MultiArray[Float64, 3]([3, 5, 4], fill=0, padding=2)
    var b = MultiArray[Float64, 4]([2, 4, 3, 17], fill=0, padding=1)
    for i in range(len(a.storage())):
        a.storage()[i] = Float64((171 * i) % 29 - 19) / 13
    for i in range(len(b.storage())):
        b.storage()[i] = Float64((133 * i) % 37 - 21) / 53
    var c = tensor_contract[w](a.view(), b.view(), [2, 0], [1, 2])
    assert_equal(c.extent(0), 5)
    assert_equal(c.extent(1), 2)
    assert_equal(c.extent(2), 17)
    for i in range(5):
        for j in range(2):
            for k in range(17):
                var total = Float64(0)
                for p in range(4):
                    for q in range(3):
                        total = a[q, i, p].fma(b[j, p, q, k], total)
                assert_equal(c[i, j, k], total)


def test_unsorted_matched_axes() raises:
    _pair[1]()
    _pair[2]()
    _pair[4]()
    _pair[8]()
    _pair[16]()


def test_full_scalar_and_order() raises:
    var a = MultiArray[Float64, 2]([2, 2], [1e20, -1e20, 1, 1])
    var b = MultiArray[Float64, 2]([2, 2], fill=1)
    var c = tensor_contract(a.view(), b.view(), [0, 1], [0, 1])
    var d = tensor_contract(a.view(), b.view(), [1, 0], [0, 1])
    assert_equal(len(c), 1)
    assert_equal(c[0], 2)
    assert_equal(d[0], 1)
    var dot = tensor_contract(b.view(), b.view(), [1, 0], [0, 1])
    assert_equal(dot[0], 4)


def test_zero_and_huge_shapes() raises:
    var a = MultiArray[Float64, 2]([2, 0], fill=0)
    var b = MultiArray[Float64, 2]([0, 3], fill=0)
    var c = tensor_contract(a.view(), b.view(), [1], [0])
    assert_equal(len(c), 6)
    for v in c.storage():
        assert_equal(v, 0)
    var huge = MultiArray[Float64, 2]([Int.max, 0], fill=0)
    with assert_raises(error=TensorError.size_overflow):
        _ = tensor_contract(huge.view(), b.view(), [1], [0])
    var z = tensor_contract(huge.view(), huge.view(), [0, 1], [0, 1])
    assert_equal(z[0], 0)


def test_axis_and_value_errors() raises:
    var a = MultiArray[Float64, 2]([2, 2], fill=1)
    var b = MultiArray[Float64, 2]([2, 3], fill=2)
    with assert_raises(error=TensorError.duplicate_axis):
        _ = tensor_contract(a.view(), a.view(), [1, 1], [0, 1])
    with assert_raises(error=TensorError.duplicate_axis):
        _ = tensor_contract(a.view(), a.view(), [1, 0], [0, 0])
    with assert_raises(error=TensorError.invalid_axis):
        _ = tensor_contract(a.view(), a.view(), [1], [2])
    with assert_raises(error=TensorError.incompatible_shapes):
        _ = tensor_contract(a.view(), b.view(), [0], [1])
    a[1, 0] = inf[DType.float64]()
    with assert_raises(error=TensorError.nonfinite_input):
        _ = tensor_contract[2](a.view(), b.view(), [1], [0])
    a[1, 0] = 1e308
    with assert_raises(error=TensorError.arithmetic_failure):
        _ = tensor_contract[2](a.view(), b.view(), [1], [0])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
