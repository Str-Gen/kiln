"""Owned Hessian extraction, symmetric matrices and grouped row traversal."""

from std.collections import Array
from std.testing import TestSuite, assert_equal, assert_raises
from std.math import nan, inf
from datastructures import (
    MixedJet,
    JetPoint,
    HessianFunction,
    DifferentiationError,
    hessian_at,
    hessian_batch,
)


struct _Polynomial(HessianFunction):
    comptime dimension = 3

    @staticmethod
    def evaluate[
        w: Int
    ](p: JetPoint[3, w]) raises DifferentiationError -> MixedJet[3, w]:
        var x = p[0]
        var y = p[1]
        var z = p[2]
        return x * x * y + y * y * z + x * z + z * z * z


struct _Positive(HessianFunction):
    comptime dimension = 2

    @staticmethod
    def evaluate[
        w: Int
    ](p: JetPoint[2, w]) raises DifferentiationError -> MixedJet[2, w]:
        return p[0].log()


struct _Last(HessianFunction):
    comptime dimension = 16

    @staticmethod
    def evaluate[
        w: Int
    ](p: JetPoint[16, w]) raises DifferentiationError -> MixedJet[16, w]:
        return p[0] * p[15]


struct _Order(HessianFunction):
    comptime dimension = 1

    @staticmethod
    def evaluate[
        w: Int
    ](p: JetPoint[1, w]) raises DifferentiationError -> MixedJet[1, w]:
        # A later row may overflow before an earlier negative reaches log.
        var x = p[0]
        var e = x.exp()
        return e + x.log()


def _check(f: MixedJet[3], a: Float64, b: Float64, c: Float64) raises:
    assert_equal(f.value(), a * a * b + b * b * c + a * c + c * c * c)
    var g: Array[Float64, 3] = [
        2 * a * b + c,
        a * a + 2 * b * c,
        b * b + a + 3 * c * c,
    ]
    var expected: Array[Array[Float64, 3], 3] = [
        [2 * b, 2 * a, 1],
        [2 * a, 2 * c, 2 * b],
        [1, 2 * b, 6 * c],
    ]
    var h = f.hessian()
    for i in range(3):
        assert_equal(f.first(i), g[i])
        for j in range(3):
            assert_equal(h[i][j], expected[i][j])
            assert_equal(h[i][j], h[j][i])
    h[2][2] = 777
    assert_equal(f.second(2, 2), 6 * c)


def test_one_point_owned_and_independent_lanes() raises:
    var row: Array[Float64, 3] = [2, 3, 4]
    var jet = hessian_at[_Polynomial](row)
    row[1] = -9
    _check(jet, 2, 3, 4)
    comptime V = SIMD[.float64, 2]
    var points: Array[V, 3] = [V(2, -3), V(3, 5), V(4, 1)]
    var batch = hessian_at[_Polynomial, 2](points)
    var h = batch.hessian()
    assert_equal(h[0][1][0], 4.0)
    assert_equal(h[1][0][1], -6.0)
    assert_equal(h[2][2][0], 24.0)
    assert_equal(h[2][2][1], 6.0)


def test_every_tail_and_unaligned_start() raises:
    for n in range(36):
        var data = List[Float64](capacity=3 * n + 2)
        for i in range(n * 3 + 2):
            data.append(Float64((i * 37 + 41) % 79 - 39) / 8)
        var saved = data.copy()
        comptime for w in [1, 2, 4, 8]:
            var batch = hessian_batch[_Polynomial, w](Span(data)[1 : 1 + 3 * n])
            assert_equal(len(batch), n)
            for i in range(n):
                _check(
                    batch[i],
                    saved[3 * i + 1],
                    saved[3 * i + 2],
                    saved[3 * i + 3],
                )
        assert_equal(data, saved)
        var owned = hessian_batch[_Polynomial, 8](Span(data)[1 : 1 + 3 * n])
        data.clear()
        if n:
            _check(owned[0], saved[1], saved[2], saved[3])


def test_large_dimension_and_unused_coordinates() raises:
    var data = List[Float64](length=16 * 9, fill=3)
    var results = hessian_batch[_Last, 8](data)
    for result in results:
        var h = result.hessian()
        for i in range(16):
            for j in range(16):
                var active = (i == 0 and j == 15) or (i == 15 and j == 0)
                assert_equal(h[i][j], Float64(1 if active else 0))
    data[60] = inf[DType.float64]()
    with assert_raises(error=DifferentiationError.nonfinite_input()):
        _ = hessian_batch[_Last, 8](data)


def test_axis_shape_and_late_errors() raises:
    comptime E = DifferentiationError
    var a: Array[Float64, 2] = [1, 2]
    var p = JetPoint[2](a)
    a[1] = 7
    assert_equal(p[1].value(), 2.0)
    for i in [-1, 2, Int.max]:
        with assert_raises(error=E.invalid_derivative(i)):
            _ = p[i]
    var partial: List[Float64] = [1, 2, 3]
    var bad: List[Float64] = [1, 2, 2, 3, 4, 5, 1, 1, 1, nan[DType.float64]()]
    var mixed: List[Float64] = [1, -1, 1000, 1, 1, 1, 1, 1, 2]
    comptime for w in [1, 2, 4, 8]:
        with assert_raises(error=E.invalid_shape()):
            _ = hessian_batch[_Positive, w](partial)
        with assert_raises(error=E.nonfinite_input()):
            _ = hessian_batch[_Positive, w](bad)
        with assert_raises(error=E.domain_error()):
            _ = hessian_batch[_Order, w](mixed)
    mixed[1] = 1000
    mixed[2] = -1
    with assert_raises(error=E.nonfinite_result()):
        _ = hessian_batch[_Order, 8](mixed)


def test_first_failing_row_in_each_tail() raises:
    comptime E = DifferentiationError
    for n in range(2, 19):
        for k in range(n - 1):
            var data = List[Float64](length=n, fill=1)
            data[k] = -1
            data[k + 1] = 1000
            with assert_raises(error=E.domain_error()):
                _ = hessian_batch[_Order, 8](data)
            data[k] = 1000
            data[k + 1] = -1
            with assert_raises(error=E.nonfinite_result()):
                _ = hessian_batch[_Order, 8](data)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
