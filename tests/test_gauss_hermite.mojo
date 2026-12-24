"""Gaussian moments, transformed whole-line integrals and callback counts."""

from std.math import cos, exp, inf, nan, sqrt
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import (
    gauss_hermite,
    SIMDIntegrand,
    QuadratureError,
    exp_sinh,
)

comptime _SQRT_PI = Float64(1.7724538509055160272981675)


struct _Exp(SIMDIntegrand):
    def __init__(out self):
        pass

    def evaluate[
        width: Int
    ](self, x: SIMD[.float64, width]) -> SIMD[.float64, width]:
        return exp(x)


struct _Bad(SIMDIntegrand):
    def __init__(out self):
        pass

    def evaluate[
        width: Int
    ](self, x: SIMD[.float64, width]) -> SIMD[.float64, width]:
        return x.eq(0).select(SIMD[.float64, width](inf[.float64]()), x)


def _moments[order: Int]() raises:
    var even = _SQRT_PI
    for degree in range(2 * order):
        var calls = 0

        def monomial(x: Float64) {mut calls, degree} -> Float64:
            calls += 1
            var y = Float64(1)
            for _ in range(degree):
                y *= x
            return y

        var v = gauss_hermite[order](monomial)
        assert_equal(calls, order)
        if degree % 2:
            assert_true(abs(v) <= 1e-14 * even)
            even *= Float64(degree) / 2
        else:
            assert_true(abs(v - even) <= 8e-14 * even)


def test_all_polynomial_moments_at_representative_orders() raises:
    comptime for order in [1, 2, 3, 7, 10, 15, 16, 24, 32, 64]:
        _moments[order]()


def test_sorted_symmetric_sampling_and_analytic_weight() raises:
    var x = List[Float64]()

    def collect(t: Float64) {mut x} -> Float64:
        x.append(t)
        return 1

    assert_true(abs(gauss_hermite[15](collect) - _SQRT_PI) < 1e-14)
    assert_equal(len(x), 15)
    assert_equal(x[7], 0)
    for i in range(1, len(x)):
        assert_true(x[i] > x[i - 1])
        assert_equal(x[i], -x[14 - i])

    def nonzero(t: Float64) -> Float64:
        return 2 * t * t

    assert_equal(gauss_hermite[1](nonzero), 0)
    assert_true(abs(gauss_hermite[2](nonzero) - _SQRT_PI) < 1e-14)


def test_scalar_and_vector_transforms() raises:
    def exponential(x: Float64) -> Float64:
        return exp(x)

    def wave(x: Float64) -> Float64:
        return cos(2 * x)

    def weighted(x: Float64) -> Float64:
        return exp(-x * x) * cos(2 * x)

    var expected = _SQRT_PI * exp(Float64(0.25))
    comptime for order in [15, 16, 32]:
        var v = gauss_hermite[order](exponential)
        assert_true(abs(v - expected) < 1e-13)
        comptime for width in [1, 2, 4, 8]:
            var y = gauss_hermite[order, width](_Exp())
            assert_true(abs(y - v) < 1e-13)
    var y = gauss_hermite[32](wave)
    assert_true(abs(y - _SQRT_PI / exp(Float64(1))) < 1e-14)
    assert_true(abs(y - 2 * exp_sinh(weighted).value) < 1e-12)


def test_nonfinite_samples_and_early_stop() raises:
    for target in range(1, 11):
        var calls = 0

        def fail(x: Float64) {mut calls, target} -> Float64:
            calls += 1
            return nan[.float64]() if calls == target else 1 + x

        with assert_raises(error=QuadratureError.nonfinite_evaluation):
            _ = gauss_hermite[10](fail)
        assert_equal(calls, target)
    with assert_raises(error=QuadratureError.nonfinite_evaluation):
        _ = gauss_hermite[15, 8](_Bad())
    with assert_raises(error=QuadratureError.nonfinite_evaluation):
        _ = gauss_hermite[3, 8](_Bad())


def test_large_weighted_products_and_cancellation() raises:
    def large(x: Float64) -> Float64:
        return 1e308

    def overflow(x: Float64) -> Float64:
        return 1.5e308

    def odd(x: Float64) -> Float64:
        return Float64(1.7e308) if x > 0 else Float64(-1.7e308)

    def tiny(x: Float64) -> Float64:
        return 1e-315

    assert_true(abs(gauss_hermite[10](large) / 1e308 - _SQRT_PI) < 1e-14)
    assert_equal(gauss_hermite[2](odd), 0)
    assert_equal(gauss_hermite[32](odd), 0)
    assert_equal(gauss_hermite[64](odd), 0)
    assert_true(abs(gauss_hermite[7](tiny) / 1e-315 - _SQRT_PI) < 1e-8)
    with assert_raises(error=QuadratureError.arithmetic_failure):
        _ = gauss_hermite[7](overflow)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
