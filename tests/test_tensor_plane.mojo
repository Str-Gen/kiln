from std.collections import Array, ImmSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    ArrayError,
    IndexedTensorView,
    MultiArray,
    TensorView,
    pack_tensor,
)


def test_each_fixed_axis_in_reversed_permutation() raises:
    var store = List[Int64]()
    for i in range(2 + 5 * 7 * 12):
        store.append(Int64(i))
    var raw = TensorView[Int64, 3, _](
        ImmSpan(store), [5, 7, 9], padding=3, offset=2
    )
    var a = IndexedTensorView(raw.permuted([2, 0, 1]), [-4, 11, -7])
    var v = a.reversed(0).reversed(2)
    for axis in range(3):
        var l = 1 if axis == 0 else 0
        var h = 1 if axis == 2 else 2
        for fixed in range(v.extent(axis)):
            var plane = v.fixed(axis, v.base(axis) + fixed)
            assert_equal(plane.base(0), v.base(l))
            assert_equal(plane.base(1), v.base(h))
            assert_equal(plane.extent(0), v.extent(l))
            assert_equal(plane.extent(1), v.extent(h))
            assert_equal(len(plane), v.extent(l) * v.extent(h))
            var expected = List[Int64]()
            var p = Array[Int, 3](fill=0)
            p[axis] = fixed
            for i in range(v.extent(l)):
                p[l] = i
                for j in range(v.extent(h)):
                    p[h] = j
                    var offset = 2 + (7 * p[1] + 6 - p[2]) * 12 + 8 - p[0]
                    var row = i + v.base(l)
                    var col = j + v.base(h)
                    assert_equal(plane.offset([row, col]), offset)
                    assert_equal(plane[row, col], store[offset])
                    expected.append(store[offset])
            comptime for w in [1, 2, 4, 8, 16]:
                assert_equal(pack_tensor[w](plane.zero_based()), expected)


def test_nested_slices_with_composed_mixed_steps() raises:
    var data = MultiArray[Int, 4]([4, 7, 11, 13], fill=-1, padding=2)
    var expected = data.copy()
    var full = IndexedTensorView(data.view(), [5, -10, 1, 3])
    var a = full.slice([8, -10, 11, 15], [4, 4, 6, 7], [-1, 2, -2, -2])
    var b = a.fixed(1, 2).reindexed([-4, 10, 20])
    var c = b.slice([-3, 15, 26], [2, 3, 4], [2, -2, -2])
    var p = c.fixed(1, 1)
    var matrix = p.zero_based().matrix()
    assert_equal(matrix.row_stride(), -2 * 7 * 11 * 15)
    assert_equal(matrix.col_stride(), 4)
    for i in range(2):
        var row = p.fixed(0, i)
        for j in range(4):
            var key = i * 4 + j + 100
            row[j] = key
            expected[2 - 2 * i, 4, 4, 4 * j] = key
            assert_equal(matrix[i, j], key)
            assert_equal(full[7 - 2 * i, -6, 5, 3 + 4 * j], key)
    for i in range(len(data.storage())):
        assert_equal(data.storage()[i], expected.storage()[i])


@fieldwise_init
struct _Unique(Movable):
    var id: Int


def test_move_only_elements_shared_after_projection() raises:
    var values = List[_Unique]()
    for i in range(24):
        values.append(_Unique(i))
    var a = MultiArray[_Unique, 3]([2, 3, 4], values^)
    var v = IndexedTensorView(a.view(), [Int.min, 0, Int.max - 3])
    var z = v.reversed(2).fixed(0, Int.min + 1).fixed(1, Int.max)
    var other = z.copy()
    for i in range(3):
        assert_equal(z[i].id, 12 + 4 * i)
        other[i].id = -i - 1
        assert_equal(a[1, i, 0].id, -i - 1)
    var moved = a^
    assert_equal(moved[1, 2, 0].id, -3)


def test_empty_planes_and_invalid_reduction() raises:
    var a = MultiArray[Int, 3]([Int.max, 0, Int.max], fill=1)
    var v = IndexedTensorView(a.view(), [1, Int.max, Int.min])
    var e = v.fixed(0, Int.max)
    assert_equal(len(e), 0)
    assert_equal(e.extent(1), Int.max)
    assert_equal(e.base(0), Int.max)
    var u = e.fixed(1, Int.min)
    assert_equal(len(u), 0)
    with assert_raises(error=ArrayError.index_out_of_bounds):
        _ = v.fixed(1, Int.max)
    with assert_raises(error=ArrayError.index_out_of_bounds):
        _ = v.fixed(-1, 0)
    with assert_raises(error=ArrayError.index_out_of_bounds):
        _ = v.fixed(3, 0)
    with assert_raises(error=ArrayError.index_out_of_bounds):
        _ = v.fixed(0, 0)
    with assert_raises(error=ArrayError.index_out_of_bounds):
        _ = v.fixed(2, Int.max)
    with assert_raises(error=ArrayError.index_out_of_bounds):
        _ = u[Int.max]


def test_nested_step_cancellation_and_unused_extremes() raises:
    var a = MultiArray[Int, 2]([1, 17], fill=2)
    var v = IndexedTensorView(a.view(), [Int.max, Int.min])
    var one = v.slice([Int.max, Int.min + 16], [1, 9], [Int.min, -2])
    var two = one.slice([0, 8], [1, 5], [Int.min, -2])
    var row = two.fixed(0, 0)
    assert_equal(row.stride(0), 4)
    for i in range(5):
        assert_equal(row.offset([i]), 4 * i)
    with assert_raises():
        _ = two.fixed(1, 5)
    with assert_raises():
        _ = one.slice([0, 8], [1, 6], [-1, -2])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
