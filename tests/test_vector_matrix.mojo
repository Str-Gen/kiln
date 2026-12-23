from std.math import inf, nan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    FixedVectorView,
    MatrixRead,
    ArrayMatrixView,
    DotProductPolicy,
    CheckedFloat64Dot,
    matrix_vector_product,
    vector_matrix_product,
)

comptime Wide = SIMD[DType.int128, 1]


@fieldwise_init
struct UserDiagonal(MatrixRead):
    comptime Element = Int64
    comptime rows = 2
    comptime cols = 2

    var scale: Int64

    def read(self, r: Int, c: Int) raises -> Int64:
        if r < 0 or r >= 2 or c < 0 or c >= 2:
            raise Error("invalid matrix coordinate")
        return self.scale if r == c else 0


struct UserDot(DotProductPolicy):
    comptime Input = Int64
    comptime Output = Int64

    @staticmethod
    def zero() -> Int64:
        return 0

    @staticmethod
    def accumulate(var total: Int64, a: Int64, b: Int64) raises -> Int64:
        return total + a * b


def test_rectangular() raises:
    var data: Array[Array[Int64, 3], 2] = [[1, 2, 3], [4, 5, 6]]
    var matrix = ArrayMatrixView(data)
    var col: Array[Int64, 3] = [7, 8, 9]
    var row: Array[Int64, 2] = [-1, 2]
    var right = matrix_vector_product(matrix, FixedVectorView(col))
    var left = vector_matrix_product(FixedVectorView(row), matrix)
    assert_equal(right[0], Wide(50))
    assert_equal(right[1], Wide(122))
    assert_equal(left[0], Wide(7))
    assert_equal(left[1], Wide(8))
    assert_equal(left[2], Wide(9))
    for i in range(2):
        for j in range(3):
            matrix[i, j] = Int64(3 * i - j)
    for seed in range(64):
        for i in range(3):
            col[i] = Int64(seed - i * 7)
        for i in range(2):
            row[i] = Int64(i * 3 - seed)
        var r = matrix_vector_product(matrix, FixedVectorView(col))
        var l = vector_matrix_product(FixedVectorView(row), matrix)
        for i in range(2):
            var expected = Wide(0)
            for j in range(3):
                expected += Wide(3 * i - j) * Wide(col[j])
            assert_equal(r[i], expected)
        for j in range(3):
            var expected = Wide(0)
            for i in range(2):
                expected += Wide(row[i]) * Wide(3 * i - j)
            assert_equal(l[j], expected)


def test_custom_and_overflow() raises:
    var a: Array[Int64, 2] = [2, -3]
    var r = matrix_vector_product[UserDot](UserDiagonal(7), FixedVectorView(a))
    assert_equal(r[0], Int64(14))
    assert_equal(r[1], Int64(-21))
    var data: Array[Array[Int64, 2], 1] = [[Int64.min, Int64.min]]
    var vector: Array[Int64, 2] = [Int64.min, Int64.min]
    with assert_raises():
        _ = matrix_vector_product(
            ArrayMatrixView(data), FixedVectorView(vector)
        )
    var negative: Array[Array[Int64, 3], 1] = [
        [Int64.min, Int64.min, Int64.min]
    ]
    var positive: Array[Int64, 3] = [Int64.max, Int64.max, Int64.max]
    with assert_raises():
        _ = matrix_vector_product(
            ArrayMatrixView(negative), FixedVectorView(positive)
        )


def test_float() raises:
    var data: Array[Array[Float64, 2], 2] = [[1.5, 0.5], [-2, 1]]
    var vector: Array[Float64, 2] = [2, 4]
    var r = matrix_vector_product[CheckedFloat64Dot](
        ArrayMatrixView(data), FixedVectorView(vector)
    )
    assert_equal(r[0], Float64(5))
    assert_equal(r[1], Float64(0))
    var l = vector_matrix_product[CheckedFloat64Dot](
        FixedVectorView(vector), ArrayMatrixView(data)
    )
    assert_equal(l[0], Float64(-5))
    assert_equal(l[1], Float64(5))
    var tiny: Array[Array[Float64, 1], 1] = [[1e-300]]
    var tiny_v: Array[Float64, 1] = [1e-300]
    var underflow = matrix_vector_product[CheckedFloat64Dot](
        ArrayMatrixView(tiny), FixedVectorView(tiny_v)
    )
    assert_equal(underflow[0], Float64(0))
    vector[0] = inf[.float64]()
    with assert_raises():
        _ = matrix_vector_product[CheckedFloat64Dot](
            ArrayMatrixView(data), FixedVectorView(vector)
        )
    vector[0] = nan[.float64]()
    with assert_raises():
        _ = vector_matrix_product[CheckedFloat64Dot](
            FixedVectorView(vector), ArrayMatrixView(data)
        )
    vector[0] = 1e300
    data[0][0] = 1e300
    with assert_raises():
        _ = matrix_vector_product[CheckedFloat64Dot](
            ArrayMatrixView(data), FixedVectorView(vector)
        )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
