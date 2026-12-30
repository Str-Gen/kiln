from std.collections import ImmSpan, MutSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    IndexedTensorView,
    MultiArray,
    TensorView,
    pack_tensor,
)


def test_all_axis_directions_and_tails() raises:
    var data = List[Int32]()
    for i in range(3 * 5 * 22 + 5):
        data.append(Int32(i - 5))
    for n in range(20):
        var a = TensorView[Int32, 3, _](
            ImmSpan(data), [3, 5, n], padding=22 - n, offset=1
        )
        var v = IndexedTensorView(a, [-1, Int.min, Int.max - 18])
        for m in range(8):
            var x = v.copy()
            for axis in range(3):
                if m & (1 << axis):
                    x = x.reversed(axis)
                assert_equal(x.base(axis), v.base(axis))
                assert_equal(x.extent(axis), v.extent(axis))
                var stride = v.stride(axis)
                assert_equal(
                    x.stride(axis), -stride if m & (1 << axis) else stride
                )
            var flat = List[Int32]()
            for i in range(3):
                var u = 2 - i if m & 1 else i
                for j in range(5):
                    var row = 4 - j if m & 2 else j
                    for k in range(n):
                        var col = n - 1 - k if m & 4 else k
                        var p = 1 + (u * 5 + row) * 22 + col
                        flat.append(data[p])
                        assert_equal(
                            x.offset([i - 1, Int.min + j, Int.max - 18 + k]), p
                        )
                        assert_equal(
                            x[i - 1, Int.min + j, Int.max - 18 + k], data[p]
                        )
            comptime for w in [1, 2, 4, 8, 16]:
                assert_equal(pack_tensor[w](x.zero_based()), flat)


def test_matrix_alias_and_involution() raises:
    var a = MultiArray[Float64, 2]([4, 7], fill=-1, padding=2)
    var x = IndexedTensorView(a.view(), [6, -3])
    var r = x.reversed(0).reversed(1)
    var matrix = r.zero_based().matrix()
    assert_equal(matrix.row_stride(), -9)
    assert_equal(matrix.col_stride(), -1)
    var restored = r.reversed(0).reversed(1)
    for i in range(4):
        for j in range(7):
            var value = Float64(i * 7 + j)
            matrix[i, j] = value
            assert_equal(r[6 + i, -3 + j], value)
            assert_equal(restored[9 - i, 3 - j], value)
            assert_equal(a[3 - i, 6 - j], value)
    for i in range(4):
        assert_equal(a.storage()[i * 9 + 7], -1)
        assert_equal(a.storage()[i * 9 + 8], -1)


def test_transposed_subview_lane_offsets() raises:
    var data = List[Int](length=11 * 20 + 1, fill=0)
    var a = TensorView[Int, 2, _](MutSpan(data), [11, 19], offset=1, padding=1)
    var sub = a.permuted([1, 0]).slice([0, 2], [10, 5], [2, 2])
    var x = IndexedTensorView(sub, [2, -1]).reversed(1)
    assert_equal(x.stride(0), 2)
    assert_equal(x.stride(1), -40)
    comptime for w in [1, 2, 4, 8, 16]:
        var rows = SIMD[.int, w](0)
        var cols = SIMD[.int, w](0)
        for i in range(w):
            rows[i] = 2 + i % 10
            cols[i] = -1 + i % 5
        var p = x.offsets([rows, cols])
        for i in range(w):
            assert_equal(Int(p[i]), 1 + 20 * (10 - 2 * (i % 5)) + 2 * (i % 10))


def test_unused_strides_and_bad_axes() raises:
    var a = MultiArray[String, 1]([1], fill="cell")
    var single = IndexedTensorView(a.view(), [Int.max]).reversed(0)
    assert_equal(single.stride(0), 0)
    single[Int.max] = "changed"
    assert_equal(a[0], "changed")
    var b = MultiArray[Int, 3]([Int.max, 0, Int.max], fill=1)
    var empty = IndexedTensorView(b.view(), [-1, Int.max, 0])
    for axis in range(3):
        var flipped = empty.reversed(axis)
        assert_equal(len(flipped), 0)
        assert_equal(flipped.stride(axis), 0)
        assert_equal(flipped.base(axis), empty.base(axis))
    for axis in [-1, 3, Int.max]:
        with assert_raises():
            _ = empty.reversed(axis)
        with assert_raises():
            _ = empty.stride(axis)


def test_reversed_contiguous_runs_with_singletons() raises:
    for pad in [0, 1]:
        for n in range(1, 18):
            var a = MultiArray[Int32, 4]([7, 1, 13, n], fill=-1, padding=pad)
            for i in range(len(a.storage())):
                a.storage()[i] = Int32(i)
            var v = IndexedTensorView(a.view(), [0, 0, 0, 0])
            var backwards = v.reversed(0).reversed(2).reversed(3)
            var mixed = v.reversed(2).reversed(3)
            var descending = List[Int32]()
            var slabs = List[Int32]()
            for i in range(7):
                for j in range(13):
                    for k in range(n):
                        descending.append(a[6 - i, 0, 12 - j, n - 1 - k])
                        slabs.append(a[i, 0, 12 - j, n - 1 - k])
            comptime for w in [1, 2, 4, 8, 16]:
                assert_equal(pack_tensor[w](backwards.zero_based()), descending)
                assert_equal(pack_tensor[w](mixed.zero_based()), slabs)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
