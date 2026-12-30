from std.collections import ImmSpan, MutSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    ArrayError,
    IndexedTensorView,
    MultiArray,
    TensorView,
    pack_tensor,
)


def test_exhaustive_small_intervals() raises:
    var data = List[Int32]()
    for i in range(13):
        data.append(Int32(17 * i))
    for n in range(11):
        var a = TensorView[Int32, 1, _](ImmSpan(data), [n], offset=2)
        var v = IndexedTensorView(a, [-4])
        for start in range(-1, n + 2):
            for count in range(0, n + 2):
                for step in range(-5, 6):
                    var ok = 0 <= start and start <= n and step != 0
                    var expected = List[Int32]()
                    for i in range(count):
                        var j = start + i * step
                        if j >= 0 and j < n:
                            expected.append(data[2 + j])
                        else:
                            ok = False
                    if ok:
                        var x = v.slice([start - 4], [count], [step])
                        assert_equal(x.base(0), 0)
                        assert_equal(x.extent(0), count)
                        assert_equal(x.stride(0), step if count > 1 else 0)
                        assert_equal(pack_tensor[4](x.zero_based()), expected)
                        if step > 0:
                            var plain = a.slice([start], [count], [step])
                            assert_equal(pack_tensor[4](plain), expected)
                    else:
                        with assert_raises():
                            _ = v.slice([start - 4], [count], [step])


def test_negative_stride_packing_against_flat_span() raises:
    for gap in [1, 2, 3, 5]:
        for n in range(1, 36):
            var width = gap * (n - 1) + 1
            var data = List[Int64]()
            for i in range(1 + width * 5):
                data.append(Int64(i))
            var v = IndexedTensorView(
                TensorView[Int64, 2, _](ImmSpan(data), [5, width], offset=1),
                [1, -width],
            )
            var backwards = v.slice([5, -1], [3, n], [-2, -gap])
            var expected = List[Int64]()
            for i in range(3):
                for j in range(n):
                    var p = (5 - 2 * i) * width - gap * j
                    assert_equal(backwards.offset([i, j]), p)
                    expected.append(data[p])
            comptime for w in [1, 2, 4, 8, 16]:
                assert_equal(pack_tensor[w](backwards.zero_based()), expected)


def test_reverse_then_select_mixed_axes() raises:
    var data = List[Int](length=1 + 9 * 6 * 11, fill=-1)
    var expected = data.copy()
    var v = IndexedTensorView(
        TensorView[Int, 3, _](MutSpan(data), [9, 6, 9], padding=2, offset=1),
        [7, -3, 19],
    )
    var r = (
        v.reversed(0).reversed(2).slice([15, -2, 26], [4, 2, 3], [-2, 3, -3])
    )
    for i in range(4):
        for j in range(2):
            for k in range(3):
                var p = 1 + (2 * i * 6 + 1 + 3 * j) * 11 + 1 + 3 * k
                r[i, j, k] = p
                expected[p] = p
                assert_equal(v[7 + 2 * i, -2 + 3 * j, 20 + 3 * k], p)
    assert_equal(data, expected)


def test_extreme_labels_and_steps() raises:
    var a = MultiArray[Int, 2]([2, 4], fill=77, padding=2)
    var x = IndexedTensorView(a.view(), [Int.min, Int.max - 3])
    var single = x.slice([Int.min + 1, Int.max], [1, 1], [Int.min, Int.max])
    assert_equal(single.offset([0, 0]), 9)
    assert_equal(single.stride(0), 0)
    assert_equal(single.stride(1), 0)
    var empty = x.slice([Int.min + 2, Int.max], [0, 0], [Int.min, -1])
    assert_equal(len(empty), 0)
    for step in [Int.max, Int.min]:
        with assert_raises(error=ArrayError.index_out_of_bounds):
            _ = x.slice([Int.min + 1, Int.max], [2, 0], [step, step])
        with assert_raises(error=ArrayError.index_out_of_bounds):
            _ = x.slice([Int.min + 2, Int.max], [0, 2], [step, step])
        with assert_raises(error=ArrayError.index_out_of_bounds):
            _ = x.slice([Int.min, Int.max], [1, Int.max], [1, step])
    with assert_raises(error=ArrayError.invalid_step):
        _ = x.slice([Int.min, Int.max], [0, 0], [-1, 0])
    with assert_raises(error=ArrayError.invalid_shape):
        _ = x.slice([Int.min, Int.max], [0, -1], [1, -1])
    with assert_raises(error=ArrayError.index_out_of_bounds):
        _ = x.slice([Int.max, Int.max], [0, 0], [-1, 1])
    with assert_raises(error=ArrayError.index_out_of_bounds):
        _ = x.slice([Int.min, Int.min], [0, 0], [1, -1])
    with assert_raises(error=ArrayError.invalid_step):
        _ = x.zero_based().slice([1, 3], [2, 4], [-1, -1])


def test_empty_huge_axes_no_pitch_products() raises:
    var a = MultiArray[Int, 3]([Int.max, 0, Int.max], fill=1)
    var x = IndexedTensorView(a.view(), [1, Int.min, Int.min])
    var y = x.slice(
        [Int.max, Int.min, Int.min], [Int.max, 0, Int.max], [-1, Int.min, 1]
    )
    assert_equal(len(y), 0)
    assert_equal(y.extent(0), Int.max)
    assert_equal(y.extent(2), Int.max)
    with assert_raises():
        _ = x.slice([Int.max, Int.min, Int.min], [Int.max, 0, 2], [-1, 1, -1])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
