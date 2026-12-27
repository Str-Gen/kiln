from std.math import inf, nan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import MultiArray, TensorError, tensor_outer


def test_rank_order_and_ignored_padding() raises:
    for size in [0, 1, 3, 7, 8, 17, 33]:
        var a = MultiArray[Float64, 2](
            [2, 3], fill=nan[DType.float64](), padding=3
        )
        var b = MultiArray[Float64, 2](
            [4, size], fill=nan[DType.float64](), padding=2
        )
        for i in range(2):
            for j in range(3):
                a[i, j] = Float64(3 * i + j - 2)
        for i in range(4):
            for j in range(size):
                b[i, j] = Float64(i * 100 + j - 1)
        var result = tensor_outer[8](a.view().permuted([1, 0]), b.view())
        assert_equal(result.extent(0), 3)
        assert_equal(result.extent(1), 2)
        assert_equal(result.extent(2), 4)
        assert_equal(result.extent(3), size)
        var k = 0
        for i in range(3):
            for j in range(2):
                for p in range(4):
                    for q in range(size):
                        assert_equal(result.storage()[k], a[j, i] * b[p, q])
                        k += 1
        assert_equal(k, len(result))


def test_alias_and_independent_result() raises:
    var a = MultiArray[Float64, 1]([17], fill=2)
    var result = tensor_outer[16](a.view(), a.view())
    a[11] = 9
    for v in result.storage():
        assert_equal(v, 4)


def test_nonfinite_and_empty() raises:
    var a = MultiArray[Float64, 1]([1], fill=inf[DType.float64]())
    var e = MultiArray[Float64, 2]([Int.max, 0], fill=0)
    assert_equal(len(tensor_outer(e.view(), a.view())), 0)
    with assert_raises(error=TensorError.nonfinite_input):
        _ = tensor_outer(a.view(), a.view())
    a[0] = 1e200
    with assert_raises(error=TensorError.arithmetic_failure):
        _ = tensor_outer(a.view(), a.view())


def test_first_failing_output_wins() raises:
    var a = MultiArray[Float64, 1]([1], fill=1e308)
    var b = MultiArray[Float64, 1]([8], fill=0)
    b[3] = 3
    b[4] = nan[DType.float64]()
    with assert_raises(error=TensorError.arithmetic_failure):
        _ = tensor_outer(a.view(), b.view())
    with assert_raises(error=TensorError.arithmetic_failure):
        _ = tensor_outer[8](a.view(), b.view())
    b[1] = inf[DType.float64]()
    with assert_raises(error=TensorError.nonfinite_input):
        _ = tensor_outer[8](a.view(), b.view())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
