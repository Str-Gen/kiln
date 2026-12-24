from std.collections import Array, ImmSpan, MutSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import MultiArray, TensorView, pack_tensor


def test_padded_aliases() raises:
    var backing = List[Int]()
    for i in range(3 * 5 * 9 + 4):
        backing.append(i)
    var expected = backing.copy()
    var whole = TensorView[Int, 3, _](
        MutSpan(backing), [3, 5, 7], offset=2, padding=2
    )
    var a = whole.slice([0, 0, 1], [2, 3, 3], [2, 2, 2])
    var b = a.permuted([2, 0, 1])
    assert_equal(len(b), 18)
    for i in range(3):
        for j in range(2):
            for k in range(3):
                var p = 2 + ((2 * j) * 5 + 2 * k) * 9 + 1 + 2 * i
                assert_equal(b.offset([i, j, k]), p)
                assert_equal(b[i, j, k], p)
                b[i, j, k] = -p
                expected[p] = -p
                assert_equal(a[j, k, i], -p)
    assert_equal(backing, expected)


def test_permutations() raises:
    var owner = MultiArray[Float64, 3]([2, 3, 5], fill=-1, padding=2)
    for i in range(2):
        for j in range(3):
            for k in range(5):
                owner[i, j, k] = Float64(100 * i + 10 * j + k)
    var a = owner.view()
    for i in range(3):
        for j in range(3):
            if i == j:
                continue
            var k = 3 - i - j
            var b = a.permuted([i, j, k])
            var expected = List[Float64]()
            var point = Array[Int, 3](fill=0)
            for x in range(a.extent(i)):
                point[i] = x
                for y in range(a.extent(j)):
                    point[j] = y
                    for z in range(a.extent(k)):
                        point[k] = z
                        var value = Float64(
                            100 * point[0] + 10 * point[1] + point[2]
                        )
                        assert_equal(b[x, y, z], value)
                        expected.append(value)
            comptime for w in [1, 2, 4, 8, 16]:
                assert_equal(pack_tensor[w](b), expected)


def test_offset_gather_and_tail() raises:
    var v = List[Int32]()
    for i in range(8 * 57 + 3):
        v.append(Int32(i - 200))
    var a = TensorView[Int32, 2, _](ImmSpan(v), [8, 56], offset=1, padding=1)
    for n in range(19):
        for d in range(1, 4):
            var sub = a.slice([1, 1], [3, n], [3, d])
            var expected = List[Int32]()
            for i in range(3):
                for j in range(n):
                    expected.append(v[2 + (1 + 3 * i) * 57 + d * j])
            comptime for w in [1, 2, 4, 8, 16]:
                assert_equal(pack_tensor[w](sub), expected)
            assert_equal(sub.extent(1), n)
    var empty = a.slice([8, 56], [0, 0], [1, 1])
    assert_equal(len(empty), 0)
    assert_equal(len(pack_tensor[8](empty)), 0)
    var single = a.slice([7, 55], [1, 1], [Int.max, Int.max])
    var single2 = single.slice([0, 0], [1, 1], [Int.max, Int.max])
    assert_equal(single2[0, 0], v[1 + 7 * 57 + 55])


def test_invalid_views() raises:
    var v = List[Int](length=20, fill=42)
    var x = TensorView[Int, 2, _](MutSpan(v), [4, 5])
    with assert_raises():
        _ = x.permuted([1, 1])
    with assert_raises():
        _ = x.permuted([-1, 1])
    with assert_raises():
        _ = x.permuted([0, 2])
    with assert_raises():
        _ = x.slice([4, 0], [1, 0], [1, 1])
    with assert_raises():
        _ = x.slice([0, 0], [2, 2], [1, Int.max])
    with assert_raises():
        _ = x.slice([0, 0], [0, 0], [0, 1])
    with assert_raises():
        _ = x.slice([0, 0], [1, 1], [-1, 1])
    with assert_raises():
        _ = x.slice([-1, 0], [0, 0], [1, 1])
    with assert_raises():
        _ = x.slice([0, 0], [1, -1], [1, 1])
    with assert_raises():
        _ = x[0, 5]
    with assert_raises():
        _ = TensorView[Int, 2, _](ImmSpan(v), [4, 5], offset=1)
    with assert_raises():
        _ = TensorView[Int, 2, _](ImmSpan(v), [0, 0], offset=21)
    with assert_raises():
        _ = TensorView[Int, 2, _](ImmSpan(v), [2, 2], offset=-1)
    with assert_raises():
        _ = TensorView[Int, 2, _](ImmSpan(v), [4, 5], padding=1)
    for i in v:
        assert_equal(i, 42)


def test_nested_slice_and_string() raises:
    var cells = MultiArray[String, 1]([37], fill="unchanged")
    var z = cells.view().slice([1], [18], [2]).slice([2], [6], [3])
    for i in range(6):
        z[i] = String(i)
    for i in range(37):
        assert_equal(
            cells[i],
            String((i - 5) // 6) if i >= 5 and i % 6 == 5 else "unchanged",
        )


def test_matrix_and_group_offsets() raises:
    var owner = MultiArray[Float64, 2]([7, 9], fill=1, padding=2)
    var v = owner.view().permuted([1, 0]).slice([0, 1], [3, 3], [3, 2])
    var coords: Array[SIMD[.int, 4], 2] = [
        SIMD[.int, 4](0, 1, 1, 2),
        SIMD[.int, 4](2, 0, 1, 1),
    ]
    var offsets = v.offsets(coords)
    var m = v.matrix()
    var alias = v.copy()
    for i in range(4):
        var x = Int(coords[0][i])
        var y = Int(coords[1][i])
        assert_equal(Int(offsets[i]), (1 + 2 * y) * 11 + 3 * x)
        m[x, y] = Float64(8 + i)
        assert_equal(alias[x, y], Float64(8 + i))
    assert_equal(owner[3, 6], 11)
    assert_equal(v.slice([3, 3], [0, 0], [1, 1]).matrix().rows(), 0)
    with assert_raises():
        _ = v[1]


def test_contiguous_dimensions_and_empty_extremes() raises:
    var a = MultiArray[Int64, 4]([3, 1, 6, 1], fill=0)
    for i in range(len(a)):
        a.storage()[i] = Int64(i)
    var v = a.view().permuted([0, 2, 1, 3])
    var values = pack_tensor[8](v)
    for i in range(18):
        assert_equal(values[i], Int64(i))
    var huge = MultiArray[UInt8, 3]([Int.max, 0, Int.max], fill=0)
    var empty = huge.view().slice([0, 0, 0], [Int.max, 0, Int.max], [1, 1, 1])
    assert_equal(len(pack_tensor[8](empty)), 0)
    with assert_raises():
        _ = empty.slice([0, 0, 1], [Int.max, 0, Int.max], [1, 1, 1])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
