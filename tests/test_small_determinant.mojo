from std.math import inf, nan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    ArrayMatrixView,
    StaticMatrixView,
    MatrixView,
    MinorMatrixView,
    ExactInt64Determinant,
    CheckedFloat64Determinant,
    small_determinant,
)

comptime Wide = SIMD[DType.int128, 1]


def test_two_by_two() raises:
    for a in range(-4, 5):
        for b in range(-4, 5):
            for c in range(-4, 5):
                for d in range(-4, 5):
                    var data: Array[Array[Int64, 2], 2] = [
                        [Int64(a), Int64(b)],
                        [Int64(c), Int64(d)],
                    ]
                    assert_equal(
                        small_determinant(ArrayMatrixView(data)),
                        Wide(a * d - b * c),
                    )


def test_three_and_four() raises:
    for seed in range(128):
        var data = Array[Int64, 9](
            fill_with=lambda (i: Int) {imm seed}: Int64(
                (seed * (i + 3) + i * i * 7) % 13 - 6
            )
        )
        var view = StaticMatrixView[3, 3](data)
        var expected = (
            Wide(data[0])
            * (Wide(data[4]) * Wide(data[8]) - Wide(data[5]) * Wide(data[7]))
            - Wide(data[1])
            * (Wide(data[3]) * Wide(data[8]) - Wide(data[5]) * Wide(data[6]))
            + Wide(data[2])
            * (Wide(data[3]) * Wide(data[7]) - Wide(data[4]) * Wide(data[6]))
        )
        assert_equal(small_determinant(view), expected)
    var upper: Array[Array[Int64, 4], 4] = [
        [2, 9, 7, -4],
        [0, -3, 8, 2],
        [0, 0, 4, 5],
        [0, 0, 0, 6],
    ]
    assert_equal(small_determinant(ArrayMatrixView(upper)), Wide(-144))
    for j in range(4):
        var old = upper[0][j]
        upper[0][j] = upper[1][j]
        upper[1][j] = old
    assert_equal(small_determinant(ArrayMatrixView(upper)), Wide(144))
    upper[0] = upper[1].copy()
    assert_equal(small_determinant(ArrayMatrixView(upper)), Wide(0))
    var backing: Array[Int64, 9] = [1, 2, 3, 4, 5, 6, 7, 8, 9]
    var m = MatrixView(Span(backing), 3, 3)
    var minor = MinorMatrixView[3, 3, drop_row=1, drop_col=1](m)
    assert_equal(small_determinant(minor), Wide(-12))


def test_extremes() raises:
    var singleton: Array[Array[Int64, 1], 1] = [[Int64.min]]
    assert_equal(small_determinant(ArrayMatrixView(singleton)), Wide(Int64.min))
    var diagonal: Array[Array[Int64, 3], 3] = [
        [Int64.min, 0, 0],
        [0, Int64.min, 0],
        [0, 0, -2],
    ]
    assert_equal(small_determinant(ArrayMatrixView(diagonal)), Wide.min)
    diagonal[2][2] = 2
    with assert_raises():
        _ = small_determinant(ArrayMatrixView(diagonal))
    var p = Int64(1) << 42
    var overflow_sum: Array[Array[Int64, 3], 3] = [
        [p, p, p],
        [p, -p, p],
        [p, p, -p],
    ]
    with assert_raises():
        _ = small_determinant(ArrayMatrixView(overflow_sum))
    assert_equal(ExactInt64Determinant.multiply(Wide.min, 1), Wide.min)
    assert_equal(
        ExactInt64Determinant.accumulate(Wide.min, Wide.min, True), Wide(0)
    )
    with assert_raises():
        _ = ExactInt64Determinant.multiply(Wide.min, -1)
    with assert_raises():
        _ = ExactInt64Determinant.accumulate(Wide.max, Wide(1), False)
    with assert_raises():
        _ = ExactInt64Determinant.accumulate(Wide.min, Wide(1), True)


def test_float() raises:
    var data: Array[Array[Float64, 2], 2] = [[1, 1], [1, 1.0000000000000002]]
    assert_equal(
        small_determinant[CheckedFloat64Determinant](ArrayMatrixView(data)),
        Float64(2.220446049250313e-16),
    )
    data[0][0] = 1e-300
    data[0][1] = 0
    data[1][0] = 0
    data[1][1] = 1e-300
    assert_equal(
        small_determinant[CheckedFloat64Determinant](ArrayMatrixView(data)),
        Float64(0),
    )
    data[0][0] = nan[.float64]()
    with assert_raises():
        _ = small_determinant[CheckedFloat64Determinant](ArrayMatrixView(data))
    data[0][0] = inf[.float64]()
    with assert_raises():
        _ = small_determinant[CheckedFloat64Determinant](ArrayMatrixView(data))
    data[0][0] = 1e300
    data[1][1] = 1e300
    with assert_raises():
        _ = small_determinant[CheckedFloat64Determinant](ArrayMatrixView(data))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
