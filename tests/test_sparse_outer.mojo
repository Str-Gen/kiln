"""Check the shape, all CSR payloads and the preallocation budget."""

from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import MatrixError, SparseVector, SparseVectorEntry as Entry


def test_rectangular_and_empty() raises:
    for m in range(13):
        for n in range(17):
            var a = List[Entry]()
            var b = List[Entry]()
            var x = List[Float64](length=m, fill=0)
            var y = List[Float64](length=n, fill=0)
            for i in range(m):
                if i % 3:
                    x[i] = Float64(i - 4) / 4
                    a.append(Entry(i, x[i]))
            for j in range(n):
                if j % 4:
                    y[j] = Float64(3 - j) / 2
                    b.append(Entry(j, y[j]))
            var left = SparseVector(m, a)
            var right = SparseVector(n, b)
            var product = left.outer(right)
            assert_equal(product.rows(), m)
            assert_equal(product.cols(), n)
            assert_equal(product.nnz(), left.nnz() * right.nnz())
            var k = 0
            for i in range(m):
                assert_equal(product.row_offsets()[i], k)
                for j in range(n):
                    var value = x[i] * y[j]
                    assert_equal(product[i, j], value)
                    if value != 0:
                        assert_equal(product.column_indices()[k], j)
                        assert_equal(product.values()[k], value)
                        k += 1
            assert_equal(product.row_offsets()[m], k)
            assert_equal(k, product.nnz())


def test_payload_limits_and_wide_columns() raises:
    var a: List[Entry] = [Entry(0, 3), Entry(3, -2)]
    var b: List[Entry] = [Entry(Int.max - 1, 5), Entry(0, -7)]
    var x = SparseVector(4, a)
    var y = SparseVector(Int.max, b)
    var limit = 5 * 8 + 4 * 16
    for budget in range(-1, limit):
        with assert_raises(error=MatrixError.storage_bounds()):
            _ = x.outer(y, max_bytes=budget)
    var z = x.outer(y, max_bytes=limit)
    assert_equal(z.cols(), Int.max)
    assert_equal(z[3, Int.max - 1], Float64(-10))
    assert_equal(z[0, 0], Float64(-21))
    assert_equal(z[1, 0], Float64(0))
    with assert_raises(error=MatrixError.storage_bounds()):
        _ = y.outer(x)
    with assert_raises(error=MatrixError.storage_bounds()):
        _ = SparseVector(Int.max // 8).outer(SparseVector(0))
    with assert_raises(error=MatrixError.storage_bounds()):
        _ = SparseVector(0).outer(y, max_bytes=7)
    assert_equal(SparseVector(0).outer(y, max_bytes=8).nnz(), 0)
    assert_equal(x.outer(SparseVector(0), max_bytes=40).nnz(), 0)


def test_underflow_and_aliases() raises:
    var tiny = bitcast[.float64](UInt64(1))
    var items: List[Entry] = [Entry(0, tiny), Entry(2, -0.5), Entry(4, 2)]
    var x = SparseVector(5, items)
    with assert_raises(error=MatrixError.storage_bounds()):
        _ = x.outer(x, max_bytes=191)
    var matrix = x.outer(x, max_bytes=192)
    assert_equal(matrix.nnz(), 6)
    assert_equal(matrix.row_offsets()[1], 1)
    assert_equal(matrix.row_offsets()[3], 3)
    assert_equal(matrix.row_offsets()[5], 6)
    assert_equal(matrix[0, 4], 2 * tiny)
    assert_equal(bitcast[.uint64](matrix[2, 0]), UInt64(0))
    assert_equal(matrix[2, 2], Float64(0.25))
    assert_equal(matrix[4, 2], Float64(-1))


def test_overflow_after_valid_row() raises:
    var items: List[Entry] = [Entry(0, 1), Entry(2, 1e308)]
    var x = SparseVector(3, items)
    with assert_raises(error=MatrixError.storage_bounds()):
        _ = x.outer(x, max_bytes=95)
    with assert_raises(error=MatrixError.arithmetic_failure()):
        _ = x.outer(x, max_bytes=96)
    assert_equal(x[2], Float64(1e308))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
