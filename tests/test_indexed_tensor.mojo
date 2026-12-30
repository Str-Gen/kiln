from std.collections import Array, ImmSpan, MutSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import IndexedTensorView, MultiArray, TensorView


def test_reindex_permuted_subarray() raises:
    var storage = List[Int]()
    for i in range(2 + 3 * 5 * 9 + 1):
        storage.append(i)
    var expected = storage.copy()
    var source = TensorView[Int, 3, _](
        MutSpan(storage), [3, 5, 7], offset=2, padding=2
    )
    var region = source.slice([0, 0, 1], [2, 3, 3], [2, 2, 2]).permuted(
        [2, 0, 1]
    )
    var v = IndexedTensorView(region, [-7, 11, 0])
    var other = v.reindexed([1, 2, 3])
    assert_equal(len(v), 18)
    for i in range(3):
        assert_equal(v.extent(i), region.extent(i))
        assert_equal(other.base(i), i + 1)
    for i in range(3):
        for j in range(2):
            for k in range(3):
                var p = 2 + (10 * j + 2 * k) * 9 + 1 + 2 * i
                var a: Array[Int, 3] = [-7 + i, 11 + j, k]
                assert_equal(v.offset(a), p)
                assert_equal(v[a], expected[p])
                v[a] = -p
                expected[p] = -p
                assert_equal(other[1 + i, 2 + j, 3 + k], -p)
                assert_equal(v.zero_based()[i, j, k], -p)
                assert_equal(region[i, j, k], -p)
    assert_equal(storage, expected)


def test_all_label_pairs_on_padded_owner() raises:
    var tile = MultiArray[String, 2]([2, 3], fill="unchanged", padding=1)
    var v = IndexedTensorView(tile.view(), [Int.min, Int.max - 2])
    v[Int.min + 1, Int.max] = "last"
    var alias = v.copy()
    for b0 in [Int.min, -23, 0, 1, Int.max - 1]:
        for b1 in [Int.min, -3, 0, 47, Int.max - 2]:
            var x = alias.reindexed([b0, b1])
            for i in range(2):
                for j in range(3):
                    assert_equal(x[i + b0, j + b1], tile[i, j])
                    assert_equal(x.offset([i + b0, j + b1]), 4 * i + j)
            assert_equal(x[b0 + 1, b1 + 2], "last")
    assert_equal(v.base(0), Int.min)
    assert_equal(tile.storage()[7], "unchanged")


def test_multilane_offset_boundaries() raises:
    var a = List[Int](length=36, fill=0)
    var v = IndexedTensorView(
        TensorView[Int, 2, _](ImmSpan(a), [3, 10], offset=1, padding=1),
        [Int.max - 2, Int.min],
    )
    comptime for w in [1, 2, 4, 8, 16]:
        var rows = SIMD[.int, w](0)
        var cols = SIMD[.int, w](0)
        for i in range(w):
            rows[i] = Int.max - 2 + i % 3
            cols[i] = Int.min + i % 10
        var positions = v.offsets([rows, cols])
        for i in range(w):
            assert_equal(Int(positions[i]), 1 + 11 * (i % 3) + i % 10)
            var bad = cols
            bad[i] = Int.max
            with assert_raises():
                _ = v.offsets([rows, bad])
            bad = rows
            bad[i] = Int.min
            with assert_raises():
                _ = v.offsets([bad, cols])


def test_invalid_label_and_indices() raises:
    var owner = MultiArray[Int, 2]([2, 4], fill=9)
    with assert_raises():
        _ = IndexedTensorView(owner.view(), [Int.max, 0])
    var x = IndexedTensorView(owner.view(), [Int.min, Int.max - 3])
    with assert_raises():
        _ = x.reindexed([0, Int.max - 2])
    with assert_raises():
        _ = x.base(-1)
    with assert_raises():
        _ = x.extent(2)
    with assert_raises():
        _ = x[1]
    with assert_raises():
        _ = x[0, 0, 0]
    with assert_raises():
        x[Int.max, Int.max] = 3
    with assert_raises():
        x[Int.min, Int.min] = 1
    with assert_raises():
        _ = x[Int.min + 2, Int.max]
    with assert_raises():
        _ = x[Int.min, Int.max - 4]
    for i in owner.storage():
        assert_equal(i, 9)


def test_empty_preserves_labels_without_addressing() raises:
    var data = List[Int]()
    var a = TensorView[Int, 3, _](ImmSpan(data), [Int.max, 0, Int.max])
    var v = IndexedTensorView(a, [1, Int.min, Int.min])
    assert_equal(len(v), 0)
    assert_equal(v.base(1), Int.min)
    with assert_raises():
        _ = v.offset([1, Int.min, Int.min])
    with assert_raises():
        _ = v.offsets(
            [SIMD[.int, 2](1), SIMD[.int, 2](Int.min), SIMD[.int, 2](Int.min)]
        )
    with assert_raises():
        _ = v.reindexed([1, Int.max, 2])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
