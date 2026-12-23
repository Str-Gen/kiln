from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    MatrixView,
    MinorMatrixView,
    FixedVectorView,
    matrix_vector_product,
)

comptime Wide = SIMD[DType.int128, 1]


def _check[r: Int, c: Int]() raises:
    var data = Array[Int64, 12](fill_with=lambda i: Int64(i))
    var matrix = MatrixView(Span(data), 3, 4)
    var minor = MinorMatrixView[3, 4, drop_row=r, drop_col=c](matrix)
    comptime rows = 3 - Int(r >= 0)
    comptime cols = 4 - Int(c >= 0)
    for i in range(rows):
        for j in range(cols):
            var actual_r = i + Int(r >= 0 and i >= r)
            var actual_c = j + Int(c >= 0 and j >= c)
            assert_equal(minor.read(i, j), Int64(actual_r * 4 + actual_c))
            minor[i, j] = Int64(100 + i * cols + j)
    for i in range(3):
        for j in range(4):
            if i == r or j == c:
                assert_equal(matrix[i, j], Int64(i * 4 + j))
            else:
                var logical_r = i - Int(r >= 0 and i > r)
                var logical_c = j - Int(c >= 0 and j > c)
                assert_equal(
                    matrix[i, j], Int64(100 + logical_r * cols + logical_c)
                )
    with assert_raises():
        _ = minor.read(-1, 0)
    with assert_raises():
        _ = minor.read(0, cols)


def test_all_deletions() raises:
    comptime for r in range(-1, 3):
        comptime for c in range(-1, 4):
            comptime if r >= 0 or c >= 0:
                _check[r, c]()


def test_reversed_and_transform() raises:
    var data = Array[Int64, 12](fill_with=lambda i: Int64(i))
    var matrix = MatrixView(
        Span(data), 3, 4, offset=11, row_stride=-4, col_stride=-1
    )
    var minor = MinorMatrixView[3, 4, drop_row=1, drop_col=2](matrix)
    var vector: Array[Int64, 3] = [1, 1, 1]
    var result = matrix_vector_product(minor, FixedVectorView(vector))
    assert_equal(result[0], Wide(29))
    assert_equal(result[1], Wide(5))
    with assert_raises():
        _ = MinorMatrixView[4, 3, drop_row=1](matrix)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
