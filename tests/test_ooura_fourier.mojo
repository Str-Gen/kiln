"""Frequency symmetry, reusable grids, work limits and analytic transforms."""

from std.math import exp, inf, nan, pi, sqrt
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    OouraFourier,
    OouraSine,
    OouraCosine,
    QuadratureError,
    QuadratureResult,
    QuadratureStatus,
    SIMDIntegrand,
)


struct _Exponential(SIMDIntegrand):
    def __init__(out self):
        pass

    def evaluate[
        width: Int
    ](self, x: SIMD[.float64, width]) -> SIMD[.float64, width]:
        return exp(-x)


def _decay(x: Float64) -> Float64:
    return exp(-x)


def _check(q: QuadratureResult, expected: Float64) raises:
    assert_equal(q.status, QuadratureStatus.converged)
    assert_true(
        abs(q.value - expected) <= 2e-12 * max(Float64(1), abs(expected))
    )
    assert_true(q.error_estimate <= 1e-12 * max(Float64(1), abs(q.value)))
    assert_true(q.levels >= 4)


def test_laplace_pairs_and_plan_reuse() raises:
    var s = OouraSine()
    var c = OouraCosine()
    assert_equal(len(s), 8)
    assert_true(s.node_count() > len(s))
    for w in [
        Float64(0.125),
        Float64(0.5),
        Float64(1),
        Float64(2),
        Float64(16),
        Float64(64),
    ]:
        var a = s.integrate(_decay, w)
        var b = c.integrate(_decay, w)
        _check(a, w / (1 + w * w))
        _check(b, 1 / (1 + w * w))
        assert_equal(s.integrate(_decay, -w).value, -a.value)
        assert_equal(c.integrate(_decay, -w).value, b.value)
        comptime for width in [1, 2, 4, 8]:
            var u = s.integrate[width](_Exponential(), w)
            var v = c.integrate[width](_Exponential(), w)
            _check(u, a.value)
            _check(v, b.value)
            assert_equal(u.evaluations, a.evaluations)
            assert_equal(v.evaluations, b.evaluations)
    var copy = s.copy()
    assert_equal(s.integrate(_decay, 1).value, copy.integrate(_decay, 1).value)


def test_transforms_and_origin_singularities() raises:
    def normal(x: Float64) -> Float64:
        return exp(-x * x)

    def lorentz(x: Float64) -> Float64:
        return 1 / (1 + x * x)

    def reciprocal(x: Float64) -> Float64:
        return 1 / x

    def reciprocal_root(x: Float64) -> Float64:
        return 1 / sqrt(x)

    var s = OouraSine(9)
    var c = OouraCosine(9)
    for w in [Float64(0.25), Float64(1), Float64(5), Float64(12)]:
        _check(c.integrate(normal, w), sqrt(Float64(pi)) * exp(-w * w / 4) / 2)
        _check(c.integrate(lorentz, w), Float64(pi) * exp(-w) / 2)
        _check(s.integrate(reciprocal, w), Float64(pi) / 2)
        _check(s.integrate(reciprocal_root, w), sqrt(Float64(pi) / (2 * w)))
        _check(c.integrate(reciprocal_root, w), sqrt(Float64(pi) / (2 * w)))


def test_partial_level_and_point_budget() raises:
    comptime for cosine in [False, True]:
        var small = OouraFourier[cosine](2)
        var plan = OouraFourier[cosine]()
        var early = small.integrate(_decay, 1)
        assert_equal(early.status, QuadratureStatus.exhausted)
        assert_equal(early.levels, 2)
        assert_equal(early.evaluations, small.node_count())
        for budget in [
            0,
            1,
            7,
            8,
            small.node_count() - 1,
            small.node_count(),
            small.node_count() + 3,
        ]:
            var calls = 0

            def count(x: Float64) {mut calls} -> Float64:
                calls += 1
                return _decay(x)

            var result = plan.integrate(count, 1, max_evaluations=budget)
            assert_equal(result.status, QuadratureStatus.exhausted)
            assert_equal(result.evaluations, budget)
            assert_equal(calls, budget)
            if budget >= small.node_count():
                assert_equal(result.levels, 2)
                assert_equal(result.value, early.value)
                assert_equal(result.error_estimate, early.error_estimate)
            elif result.levels == 0:
                assert_equal(result.value, 0)
                assert_equal(result.error_estimate, inf[.float64]())
            var v = plan.integrate[8](_Exponential(), 1, max_evaluations=budget)
            assert_equal(v.status, result.status)
            assert_equal(v.evaluations, budget)
            assert_equal(v.levels, result.levels)
            assert_true(abs(v.value - result.value) < 1e-13)


def test_zero_frequency_tiny_target_and_no_signal() raises:
    var calls = 0

    def zero(x: Float64) {mut calls} -> Float64:
        calls += 1
        return 0

    var sine = OouraSine()
    var cosine = OouraCosine()
    var z = sine.integrate(zero, -0.0)
    assert_equal(z.status, QuadratureStatus.converged)
    assert_equal(z.value, 0)
    assert_equal(z.error_estimate, 0)
    assert_equal(z.evaluations, 0)
    with assert_raises(error=QuadratureError.invalid_frequency):
        _ = cosine.integrate(zero, 0)
    assert_equal(calls, 0)
    var unseen = cosine.integrate(zero, 3)
    assert_equal(unseen.status, QuadratureStatus.sampled_zero)
    assert_equal(unseen.error_estimate, inf[.float64]())
    assert_equal(calls, unseen.evaluations)
    var tiny = sine.integrate(
        _decay, 1, absolute_tolerance=1e-30, relative_tolerance=0
    )
    assert_equal(tiny.status, QuadratureStatus.resolution_limit)


def test_validation_and_nonfinite_integrand() raises:
    for count in [-1, 0, 14]:
        with assert_raises(error=QuadratureError.invalid_budget):
            _ = OouraSine(count)
    var s = OouraSine()
    var calls = 0

    def bad(x: Float64) {mut calls} -> Float64:
        calls += 1
        return nan[.float64]() if calls == 2 else x

    with assert_raises(error=QuadratureError.invalid_tolerance):
        _ = s.integrate(bad, 0, relative_tolerance=-1)
    with assert_raises(error=QuadratureError.nonfinite_input):
        _ = s.integrate(bad, inf[.float64]())
    with assert_raises(error=QuadratureError.invalid_budget):
        _ = s.integrate(bad, 1, max_evaluations=-1)
    assert_equal(calls, 0)
    with assert_raises(error=QuadratureError.nonfinite_evaluation):
        _ = s.integrate(bad, 1)
    assert_equal(calls, 2)
    with assert_raises(error=QuadratureError.arithmetic_failure):
        _ = s.integrate(_decay, 1e-310)
    with assert_raises(error=QuadratureError.arithmetic_failure):
        _ = s.integrate(_decay, 1e300)


@fieldwise_init
struct _ScaledDecay(SIMDIntegrand):
    var amplitude: Float64

    def evaluate[w: Int](self, x: SIMD[.float64, w]) -> SIMD[.float64, w]:
        return exp(-x) * self.amplitude


def test_unresolved_origin_and_range_of_amplitudes() raises:
    var cosine = OouraCosine()

    def singular(x: Float64) -> Float64:
        return 1 / x

    var divergent = cosine.integrate(singular, 1)
    assert_equal(divergent.status, QuadratureStatus.unresolved_tail)
    assert_true(divergent.error_estimate > 1)
    for amplitude in [
        Float64(1e-300),
        Float64(1e-281),
        Float64(1e275),
        Float64(1e300),
    ]:
        comptime for w in [1, 2, 4, 8]:
            var v = cosine.integrate[w](
                _ScaledDecay(amplitude), 2, absolute_tolerance=0
            )
            assert_equal(v.status, QuadratureStatus.converged)
            assert_true(abs(v.value / amplitude - 0.2) < 2e-13)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
