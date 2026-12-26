"""Polynomial exactness, global error refinement, open nodes and budgets."""

from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from std.math import atan, exp, inf, nan, isfinite
from datastructures import (
    gauss_kronrod,
    SIMDIntegrand,
    QuadratureStatus,
    QuadratureError,
    gauss_legendre,
)


struct _Peak(SIMDIntegrand):
    def __init__(out self):
        pass

    def evaluate[
        width: Int
    ](self, x: SIMD[.float64, width]) -> SIMD[.float64, width]:
        var z = (x - 0.25) * 64
        return 64 / (1 + z * z)


struct _Abs(SIMDIntegrand):
    def __init__(out self):
        pass

    def evaluate[
        width: Int
    ](self, x: SIMD[.float64, width]) -> SIMD[.float64, width]:
        return abs(x - 0.125)


def _peak(x: Float64) -> Float64:
    var z = (x - 0.25) * 64
    return 64 / (1 + z * z)


def test_kronrod_polynomial_moments_and_node_order() raises:
    comptime for order in [15, 21, 31]:
        comptime g = (order - 1) // 2
        for d in range(3 * g + 2 + g % 2):
            var points = List[Float64]()

            def power(x: Float64) {mut points, d} -> Float64:
                points.append(x)
                var result = Float64(1)
                for _ in range(d):
                    result *= x
                return result

            var s = gauss_kronrod[order](power, -1, 1, max_evaluations=order)
            assert_equal(s.evaluations, order)
            assert_equal(s.panels, 1)
            assert_equal(len(points), order)
            var last = Float64(-1)
            for x in points:
                assert_true(last < x and x < 1)
                last = x
            var exact = Float64(0) if d % 2 else 2 / Float64(d + 1)
            assert_true(abs(s.value - exact) < 2e-14)
            if d < 2 * g:
                assert_equal(s.status, QuadratureStatus.converged)
                assert_true(s.error_estimate <= 1e-12)
            var coarse = gauss_legendre[g](power, -1, 1)
            assert_true(abs(abs(coarse - s.value) - s.error_estimate) < 1e-14)


def test_adaptation_and_simd() raises:
    var exact = atan(Float64(48)) + atan(Float64(80))
    comptime for order in [15, 21, 31]:
        var a = gauss_kronrod[order](_peak, -1, 1)
        assert_equal(a.status, QuadratureStatus.converged)
        assert_true(abs(a.value - exact) < 2e-12)
        assert_true(a.panels > 1)
        assert_equal(a.evaluations, (2 * a.panels - 1) * order)
        assert_true(a.error_estimate <= 4e-12)
        comptime for width in [1, 2, 4, 8]:
            var b = gauss_kronrod[order, width](_Peak(), 1, -1)
            assert_equal(b.status, a.status)
            assert_equal(b.evaluations, a.evaluations)
            assert_equal(b.panels, a.panels)
            assert_equal(b.value, -a.value)
            assert_equal(b.error_estimate, a.error_estimate)
            var c = gauss_kronrod[order, width](_Abs(), -1, 1)
            assert_equal(c.status, QuadratureStatus.converged)
            assert_true(abs(c.value - 1.015625) < 1e-13)


def test_budget_never_leaves_half_a_split() raises:
    for limit in [0, 1, 14, 15, 16, 29, 30, 44, 45, 46, 74, 75, 104]:
        var calls = 0

        def count(x: Float64) {mut calls} -> Float64:
            calls += 1
            return _peak(x)

        var s = gauss_kronrod(count, -1, 1, max_evaluations=limit)
        assert_equal(calls, s.evaluations)
        assert_equal(s.panels, (limit + 15) // 30)
        assert_equal(s.status, QuadratureStatus.exhausted)
        assert_equal(s.evaluations, max(0, 30 * s.panels - 15))
        if not s.panels:
            assert_equal(s.value, 0)
            assert_equal(s.error_estimate, inf[.float64]())
        else:
            assert_true(isfinite(s.error_estimate))
            assert_true(s.value > 0)
        if s.panels == 2:
            var l = gauss_kronrod(_peak, -1, 0, max_evaluations=15)
            var r = gauss_kronrod(_peak, 0, 1, max_evaluations=15)
            assert_true(abs(s.value - l.value - r.value) < 1e-14)
            assert_true(
                abs(s.error_estimate - l.error_estimate - r.error_estimate)
                < 1e-14
            )


def test_empty_zero_cancel_and_resolution() raises:
    var calls = 0

    def zero(x: Float64) {mut calls} -> Float64:
        calls += 1
        return x - x

    var e = gauss_kronrod(zero, 42, 42, max_evaluations=0)
    assert_equal(e.status, QuadratureStatus.converged)
    assert_equal(e.error_estimate, 0)
    assert_equal(e.panels, 0)
    var narrow = gauss_kronrod(zero, 1e16, 1e16 + 2)
    assert_equal(narrow.status, QuadratureStatus.resolution_limit)
    assert_equal(calls, 0)
    var z = gauss_kronrod(zero, -1, 1)
    assert_equal(z.status, QuadratureStatus.sampled_zero)
    assert_equal(z.error_estimate, inf[.float64]())
    assert_equal(calls, 15)

    def odd(x: Float64) -> Float64:
        return x

    var c = gauss_kronrod(odd, -2, 2)
    assert_equal(c.status, QuadratureStatus.converged)
    assert_true(abs(c.value) < 1e-15)
    var tight = gauss_kronrod(
        odd, -2, 2, absolute_tolerance=1e-30, relative_tolerance=0
    )
    assert_equal(tight.status, QuadratureStatus.resolution_limit)


def test_extreme_intervals() raises:
    def tiny(x: Float64) -> Float64:
        return 1e-308

    def tall(x: Float64) -> Float64:
        return 1e308

    var wide = gauss_kronrod(tiny, -1e308, 1e308)
    assert_true(abs(wide.value - 2) < 1e-14)
    var narrow = gauss_kronrod(tall, -1e-308, 1e-308)
    assert_true(abs(narrow.value - 2) < 1e-14)
    with assert_raises(error=QuadratureError.arithmetic_failure):
        _ = gauss_kronrod(tall, -2, 2)


def test_errors_and_callback_cutoff() raises:
    var calls = 0

    def fail(x: Float64) {mut calls} -> Float64:
        calls += 1
        return nan[.float64]() if calls >= 7 else exp(x)

    with assert_raises(error=QuadratureError.nonfinite_input):
        _ = gauss_kronrod(fail, 0, nan[.float64]())
    with assert_raises(error=QuadratureError.invalid_budget):
        _ = gauss_kronrod(fail, 0, 1, max_evaluations=-1)
    with assert_raises(error=QuadratureError.invalid_tolerance):
        _ = gauss_kronrod(
            fail, 0, 0, relative_tolerance=0, absolute_tolerance=0
        )
    assert_equal(calls, 0)
    with assert_raises(error=QuadratureError.nonfinite_evaluation):
        _ = gauss_kronrod(fail, 0, 1)
    assert_equal(calls, 7)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
