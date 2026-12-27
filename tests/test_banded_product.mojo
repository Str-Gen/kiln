from std.testing import TestSuite, assert_equal, assert_raises
from std.math import nan
from datastructures import BandedMatrix, MatrixError


def test_products_agree() raises:
    for m in range(19):
        for n in range(17):
            var a = BandedMatrix(m, n, m // 3, n // 2)
            var x = List[Float64]()
            for i in range(m):
                x.append(Float64(i - 4) / 3)
                for j in range(n):
                    if -a.upper() <= i - j <= a.lower():
                        a.set(i, j, Float64(i * 33 + j - 10) / 11)
            var y = a.transpose().matvec(x)
            comptime for w in [1, 2, 4, 8]:
                assert_equal(a.transpose_matvec[w](x), y)


def test_untouched_tail_and_errors() raises:
    var a = BandedMatrix(4, 1, 1, 0)
    var x: List[Float64] = [1, 2, nan[.float64](), 3]
    assert_equal(a.transpose_matvec[4](x)[0], 0.0)
    x[1] = nan[.float64]()
    with assert_raises(error=MatrixError.nonfinite_input()):
        _ = a.transpose_matvec(x)
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = a.transpose_matvec(x[:1])
    var z = BandedMatrix(0, Int.max, 0, 0)
    with assert_raises(error=MatrixError.storage_bounds()):
        _ = z.transpose_matvec(x[:0])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
