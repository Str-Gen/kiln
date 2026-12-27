from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import BandedMatrix, MatrixError


def test_packed_rows_and_transpose() raises:
    for m in range(9):
        for n in range(10):
            var a = BandedMatrix(m, n, m // 2, n // 3)
            for i in range(m):
                for j in range(n):
                    if -a.upper() <= i - j <= a.lower():
                        a.set(i, j, Float64(100 * i + j))
            var b = a.transpose()
            assert_equal(b.rows(), n)
            assert_equal(b.cols(), m)
            assert_equal(b.lower(), a.upper())
            assert_equal(b.upper(), a.lower())
            var total = 0
            for i in range(m):
                var row = a.band_row(i)
                var k = 0
                for j in range(n):
                    assert_equal(b[j, i], a[i, j])
                    if -a.upper() <= i - j <= a.lower():
                        assert_equal(row[k], a[i, j])
                        k += 1
                assert_equal(len(row), k)
                total += k
            assert_equal(total, a.stored_count())
            with assert_raises(error=MatrixError.index_out_of_bounds()):
                _ = a.band_row(m)


def test_empty_huge_axis() raises:
    var a = BandedMatrix(Int.max, 0, 0, 0)
    var b = a.transpose()
    assert_equal(b.stored_count(), 0)
    assert_equal(b.cols(), Int.max)
    assert_equal(len(a.band_row(Int.max - 1)), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
