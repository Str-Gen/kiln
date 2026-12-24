from std.collections import Array
from std.math import iota
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import ArrayError, MultiArray


def test_shape_and_storage() raises:
    for m in range(5):
        for n in range(6):
            for d in range(8):
                for pad in range(4):
                    var x = MultiArray[Int, 3]([m, n, d], fill=-1, padding=pad)
                    var model = List[Int](
                        length=m * n * (d + pad) if d else 0, fill=-1
                    )
                    assert_equal(len(x), m * n * d)
                    assert_equal(x.extent(0), m)
                    assert_equal(x.extent(1), n)
                    assert_equal(x.extent(2), d)
                    var index = 0
                    for i in range(m):
                        for j in range(n):
                            for k in range(d):
                                var flat = (i * n + j) * (d + pad) + k
                                var p: Array[Int, 3] = [i, j, k]
                                assert_equal(x.offset(p), flat)
                                x[i, j, k] = index
                                model[flat] = index
                                assert_equal(x[p], index)
                                index += 1
                    assert_equal(len(model), len(x.storage()))
                    for i in range(len(model)):
                        assert_equal(x.storage()[i], model[i])


def test_array_offsets() raises:
    var x = MultiArray[UInt8, 3]([17, 11, 7], fill=3, padding=2)
    comptime for w in [1, 2, 4, 8, 16]:
        var a = iota[.int, w](Int(0))
        var b = (a * 7 + 2) % 11
        var c = (a * 5 + 1) % 7
        var coords: Array[SIMD[.int, w], 3] = [a, b, c]
        var indexes = x.offsets(coords)
        for i in range(w):
            assert_equal(
                Int(indexes[i]),
                (i * 11 + (7 * i + 2) % 11) * 9 + (5 * i + 1) % 7,
            )
        for lane in range(w):
            var invalid = coords.copy()
            invalid[2][lane] = 7
            with assert_raises():
                _ = x.offsets(invalid)
            invalid[2][lane] = -1
            with assert_raises():
                _ = x.offsets(invalid)


def test_checked_dimensions() raises:
    with assert_raises():
        _ = MultiArray[Int64, 2]([Int.max // 8 + 1, 1], fill=0)
    with assert_raises():
        _ = MultiArray[UInt8, 2]([2, Int.max // 2 + 1], fill=0)
    with assert_raises():
        _ = MultiArray[UInt8, 1]([1], fill=0, padding=Int.max)
    with assert_raises():
        _ = MultiArray[Int, 3]([0, 2, -1], fill=0)
    with assert_raises():
        _ = MultiArray[Int, 1]([0], fill=0, padding=-1)
    with assert_raises():
        _ = MultiArray[Int, 1]([2], [1, 2, 3])
    with assert_raises():
        _ = MultiArray[Int, 2]([2, 2], [1, 2, 3, 4], padding=1)
    var z = MultiArray[Float64, 4](
        [Int.max, Int.max, 0, Int.max], fill=0, padding=Int.max
    )
    assert_equal(len(z), 0)
    assert_equal(len(z.storage()), 0)
    with assert_raises():
        _ = z[0, 0, 0, 0]
    with assert_raises():
        _ = z.extent(-1)
    with assert_raises():
        _ = z.extent(4)
    var x = MultiArray[Int, 2]([2, 3], fill=7, padding=3)
    with assert_raises():
        x[-1, 0] = 9
    with assert_raises():
        x[0, 3] = 9
    with assert_raises():
        x[2, 0] = 9
    with assert_raises():
        x[1, Int.max] = 9
    with assert_raises():
        _ = x[0]
    with assert_raises():
        _ = x[1, 2, 0]
    for v in x.storage():
        assert_equal(v, 7)


@fieldwise_init
struct _Unique(Movable):
    var value: Int


def test_generic_ownership() raises:
    var a = MultiArray[String, 1]([2], ["kiln", "mojo", "guard"], padding=1)
    var b = a.copy()
    b[1] += "!"
    assert_equal(a[1], "mojo")
    assert_equal(b[1], "mojo!")
    assert_equal(a.storage()[2], "guard")
    var cells = List[_Unique]()
    for i in range(8):
        cells.append(_Unique(i))
    var c = MultiArray[_Unique, 2]([2, 4], cells^)
    c[1, 2].value += 3
    assert_equal(c.storage()[6].value, 9)
    var d = c^
    assert_equal(d[1, 2].value, 9)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
