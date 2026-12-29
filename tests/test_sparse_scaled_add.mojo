"""Check the sparse union against dense arithmetic and FMA residuals."""

from std.math import inf, ldexp, nan
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import MatrixError, SparseVector, SparseVectorEntry as Entry


def test_support_union() raises:
    for n in [0, 1, 2, 13, 64, 127]:
        for shift in range(17):
            var a = List[Entry]()
            var b = List[Entry]()
            var left = List[Float64](length=n, fill=0)
            var right = List[Float64](length=n, fill=0)
            for i in range(n):
                if (i * 13 + shift) % 4:
                    left[i] = Float64(i % 11 - 5) / 4
                    a.append(Entry(i, left[i]))
                if (i + shift) % 3:
                    right[i] = Float64((i + shift) % 11 - 5) / 8
                    b.append(Entry(i, right[i]))
            var x = SparseVector(n, a)
            var y = SparseVector(n, b)
            for alpha in [Float64(0), Float64(1), Float64(-0.5)]:
                for beta in [Float64(-0.0), Float64(1), Float64(2)]:
                    var z = x.scaled_add(y, alpha, beta)
                    assert_equal(len(z), n)
                    var k = 0
                    for i in range(n):
                        var want = alpha * left[i] + beta * right[i]
                        assert_equal(z[i], want)
                        if want != 0:
                            assert_equal(z.indices()[k], i)
                            assert_equal(z.values()[k], want)
                            k += 1
                    assert_equal(z.nnz(), k)
            assert_equal(x.scaled_add(x, 1, -1).nnz(), 0)
            assert_equal(y.scaled_add(y).nnz(), y.nnz())


def _last(value: Float64) raises -> SparseVector:
    var entries: List[Entry] = [Entry(Int.max - 1, value)]
    return SparseVector(Int.max, entries)


def test_one_rounding_and_aliasing() raises:
    var last = Int.max - 1
    var peak = bitcast[.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    var tiny = bitcast[.float64](UInt64(1))
    var x = _last(peak)
    var y = _last(tiny)
    var zero = SparseVector(Int.max)
    assert_equal(y.scaled_add(y, 0.5, 0.5)[last], tiny)
    assert_equal(y.scaled_add(zero, -0.5, 0).nnz(), 0)
    assert_equal(x.scaled_add(x, peak, -peak).nnz(), 0)
    assert_equal(x.scaled_add(x, 3, -2)[last], peak)
    assert_equal(x.scaled_add(y, 0, 1)[last], tiny)
    var eps = ldexp(Float64(1), -52)
    var a = _last(1 + eps)
    var b = _last(-0.5)
    var residual = (1 + eps).fma(1 - eps, -1)
    assert_equal(a.scaled_add(b, 1 - eps, 2)[last], residual)
    var first: List[Entry] = [Entry(0, -2)]
    var z = SparseVector(Int.max, first).scaled_add(x)
    x = zero^
    assert_equal(x.nnz(), 0)
    assert_equal(z.nnz(), 2)
    assert_equal(z[0], Float64(-2))
    assert_equal(z[last], peak)


def test_rejected_sums() raises:
    var x = _last(1e308)
    var empty = SparseVector(0)
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = empty.scaled_add(x, 0, 0)
    for value in [inf[.float64](), -inf[.float64](), nan[.float64]()]:
        with assert_raises(error=MatrixError.nonfinite_input()):
            _ = empty.scaled_add(empty, 0, value)
        with assert_raises(error=MatrixError.nonfinite_input()):
            _ = x.scaled_add(x, value)
    with assert_raises(error=MatrixError.arithmetic_failure()):
        _ = x.scaled_add(x)
    with assert_raises(error=MatrixError.arithmetic_failure()):
        _ = x.scaled_add(x, 0, 2)
    assert_equal(x[Int.max - 1], Float64(1e308))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
