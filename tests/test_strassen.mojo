"""Strassen products against integer sums, matmul and the error bound."""

from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import MatrixError, MatrixView, matmul, strassen
from datastructures.strassen import _halving_product


def _integers(count: Int, span: Int, mut state: UInt64) -> List[Int]:
    var data = List[Int](capacity=count)
    for _ in range(count):
        state = state * 6364136223846793005 + 1442695040888963407
        data.append(Int(state >> 33) % (2 * span + 1) - span)
    return data^


def _floats(data: ImmSpan[Int, _]) -> List[Float64]:
    var out = List[Float64](capacity=len(data))
    for value in data:
        out.append(Float64(value))
    return out^


def _sums(
    x: ImmSpan[Int, _], y: ImmSpan[Int, _], m: Int, k: Int, n: Int
) -> List[Float64]:
    var out = List[Float64](capacity=m * n)
    for i in range(m):
        for j in range(n):
            var total = 0
            for p in range(k):
                total += x[i * k + p] * y[p * n + j]
            out.append(Float64(total))
    return out^


def test_small_blocks_at_every_depth() raises:
    # Padding and uneven shapes, without waiting for the public cutoff.
    var state = UInt64(1969)
    for m in range(1, 10):
        for k in range(1, 10):
            for n in range(1, 10):
                var x = _integers(m * k, 1000, state)
                var y = _integers(k * n, 1000, state)
                var expected = _sums(x, y, m, k, n)
                var p = _floats(x)
                var q = _floats(y)
                var a = MatrixView(Span(p), m, k)
                var b = MatrixView(Span(q), k, n)
                for levels in range(1, 5):
                    assert_equal(_halving_product[1](a, b, levels), expected)
                    assert_equal(_halving_product[4](a, b, levels), expected)


def test_integers_around_the_cutoff() raises:
    var state = UInt64(354)
    for shape in [
        (127, 127, 127),
        (128, 128, 128),
        (129, 129, 129),
        (129, 128, 300),
        (129, 200, 131),
        (256, 130, 129),
        (257, 259, 258),
        (130, 513, 140),
    ]:
        var (m, k, n) = shape
        var x = _integers(m * k, 1 << 15, state)
        var y = _integers(k * n, 1 << 15, state)
        var expected = _sums(x, y, m, k, n)
        var p = _floats(x)
        var q = _floats(y)
        var a = MatrixView(Span(p), m, k)
        var b = MatrixView(Span(q), k, n)
        comptime for width in [1, 2, 4, 8]:
            assert_equal(strassen[width](a, b), expected)
        assert_equal(matmul[4](a, b), expected)


def test_strides_and_aliases() raises:
    var state = UInt64(7)
    var n = 150
    var x = _integers(n * (n + 3) + 2, 99, state)
    var p = _floats(x)
    var a = MatrixView(Span(p), n, n, offset=2, row_stride=n + 3)
    var flipped = a.slice(n - 1, n - 1, n, n, row_step=-1, col_step=-1)
    assert_equal(strassen[4](a, a), matmul[4](a, a))
    assert_equal(strassen[4](a, a.transpose()), matmul[4](a, a.transpose()))
    assert_equal(strassen[2](flipped, a), matmul[2](flipped, a))
    assert_equal(_floats(x), p)


def test_error_bound() raises:
    # Both methods stay within their bounds of the exact product, so their
    # distance is within the sum. Two levels leave an inner size of 65.
    var state = UInt64(12)
    var n = 260
    var p = List[Float64]()
    var q = List[Float64]()
    for _ in range(n * n):
        state = state * 6364136223846793005 + 1442695040888963407
        p.append(Float64(Int(state >> 11)) / Float64(1 << 53) - 0.5)
        state = state * 6364136223846793005 + 1442695040888963407
        q.append(Float64(Int(state >> 11)) / Float64(1 << 53) - 0.5)
    var a = MatrixView(Span(p), n, n)
    var b = MatrixView(Span(q), n, n)
    var c = matmul[8](a, b)
    var d = strassen[8](a, b)
    var unit = 0.25 / Float64(1 << 53)
    var bound = Float64(144 * (65 * 65 + 5 * 65) + n * n) * unit
    var differ = False
    for i in range(n * n):
        assert_true(abs(c[i] - d[i]) <= bound)
        differ = differ or c[i] != d[i]
    assert_true(differ)
    # At or below the cutoff the reductions agree exactly.
    var small = a.slice(0, 0, 128, 250)
    var tall = b.slice(0, 0, 250, 260)
    assert_equal(strassen[8](small, tall), matmul[8](small, tall))


def test_small_result_beside_large_entries() raises:
    # The bound is relative to the whole matrix, unlike that of matmul.
    var n = 130
    var p = List[Float64](length=n * n, fill=0)
    var q = List[Float64](length=n * n, fill=0)
    for i in range(n):
        p[i * n + i] = Float64(1 << 60) if i < n // 2 else Float64(1)
        q[i * n + i] = 1
    var a = MatrixView(Span(p), n, n)
    var b = MatrixView(Span(q), n, n)
    assert_equal(matmul(a, b), p)
    var c = strassen(a, b)
    assert_equal(c[0], Float64(1 << 60))
    assert_equal(c[n * n - 1], 0)


def test_errors_and_empty_shapes() raises:
    var n = 130
    var p = List[Float64](length=n * n, fill=0)
    var a = MatrixView(Span(p).as_imm(), n, n)
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = strassen(a, a.slice(0, 0, n - 1, n))
    assert_equal(len(strassen(a.slice(0, 0, 0, n), a)), 0)
    assert_equal(len(strassen(a, a.slice(0, 0, n, 0))), 0)
    assert_equal(
        strassen(a.slice(0, 0, 2, 0), a.slice(0, 0, 0, 2)),
        List[Float64](length=4, fill=0),
    )
    var bad = p.copy()
    bad[n * n - 1] = Float64.max_finite * 2
    with assert_raises(error=MatrixError.nonfinite_input()):
        _ = strassen(a, MatrixView(Span(bad), n, n))
    # The product is finite, but the sum of two diagonal blocks is not.
    for i in range(n):
        p[i * n + i] = 0.75 * Float64.max_finite
        bad[i * n + i] = 0.5
    var large = MatrixView(Span(p), n, n)
    var half = MatrixView(Span(bad), n, n)
    assert_equal(matmul(large, half)[0], 0.375 * Float64.max_finite)
    with assert_raises(error=MatrixError.arithmetic_failure()):
        _ = strassen(large, half)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
