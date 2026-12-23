from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    FixedVectorView,
    StaticMatrixView,
    MatrixView,
    matrix_vector_product,
)

comptime Wide = SIMD[DType.int128, 1]


def test_padded() raises:
    var data = Array[Int64, 10](fill_with=lambda i: Int64(i))
    var view = StaticMatrixView[2, 3, row_stride=5, offset=1](data)
    assert_equal(view.read(0, 0), Int64(1))
    assert_equal(view.read(0, 2), Int64(3))
    assert_equal(view.read(1, 0), Int64(6))
    assert_equal(view.read(1, 2), Int64(8))
    view[1, 1] = 77
    assert_equal(view.read(1, 1), Int64(77))
    var col: Array[Int64, 3] = [1, 2, -1]
    var result = matrix_vector_product(view, FixedVectorView(col))
    assert_equal(result[0], Wide(2))
    assert_equal(result[1], Wide(152))
    with assert_raises():
        _ = view.read(-1, 0)
    with assert_raises():
        _ = view.read(0, 3)
    assert_equal(data[7], Int64(77))
    assert_equal(data[4], Int64(4))
    assert_equal(data[5], Int64(5))


def test_reverse_and_unused_strides() raises:
    var data = Array[Int64, 10](fill_with=lambda i: Int64(i))
    var view = StaticMatrixView[2, 3, row_stride=-5, col_stride=-1, offset=8](
        data
    )
    for i in range(2):
        for j in range(3):
            assert_equal(view.read(i, j), Int64(8 - 5 * i - j))
    view[1, 2] = -9
    assert_equal(data[1], Int64(-9))
    var words: Array[String, 4] = ["a", "b", "c", "d"]
    var single_row = StaticMatrixView[
        1, 2, row_stride=Int.min, col_stride=2, offset=1
    ](words)
    assert_equal(single_row.read(0, 0), "b")
    assert_equal(single_row.read(0, 1), "d")
    single_row[0, 1] = "z"
    assert_equal(words[3], "z")
    var last = StaticMatrixView[
        1, 1, row_stride=Int.min, col_stride=Int.min, offset=3
    ](words)
    assert_equal(last.read(0, 0), "z")


def _check_static[r: Int, c: Int, rs: Int, cs: Int, off: Int]() raises:
    var data = Array[Int64, 32](fill_with=lambda i: Int64(i - 3))
    var view = StaticMatrixView[r, c, row_stride=rs, col_stride=cs, offset=off](
        data
    )
    var expected = Array[Int64, 32](fill_with=lambda i: Int64(i - 3))
    var dynamic = MatrixView(
        Span(expected), r, c, row_stride=rs, col_stride=cs, offset=off
    )
    for i in range(r):
        for j in range(c):
            assert_equal(view.read(i, j), dynamic[i, j])
            assert_equal(view.read(i, j), Int64(off + i * rs + j * cs - 3))
            view[i, j] = Int64(i * 7 + j)
            dynamic[i, j] = Int64(i * 7 + j)
    for i in range(32):
        assert_equal(data[i], expected[i])


def test_dynamic_overlap() raises:
    _check_static[3, 4, 5, 1, 1]()
    _check_static[3, 4, 1, 5, 1]()
    _check_static[2, 3, -5, 2, 10]()
    _check_static[3, 2, 2, -7, 8]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
