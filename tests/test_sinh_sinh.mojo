"""Whole-line integrals, tails, work limits and independent SIMD columns."""

from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import sqrt, exp, inf, nan, isfinite
from datastructures import (
    sinh_sinh,
    SIMDIntegrand,
    QuadratureError,
    QuadratureStatus,
    QuadratureResult,
    exp_sinh,
)


struct _Bell(SIMDIntegrand):
    def __init__(out self):
        pass

    def evaluate[
        width: Int
    ](self, x: SIMD[.float64, width]) -> SIMD[.float64, width]:
        return exp(-x * x)


struct _Cauchy(SIMDIntegrand):
    def __init__(out self):
        pass

    def evaluate[
        width: Int
    ](self, x: SIMD[.float64, width]) -> SIMD[.float64, width]:
        return 1 / (1 + x * x)


struct _Fail(SIMDIntegrand):
    def __init__(out self):
        pass

    def evaluate[
        width: Int
    ](self, x: SIMD[.float64, width]) -> SIMD[.float64, width]:
        return x.eq(0).select(SIMD[.float64, width](nan[.float64]()), x)


def _bell(x: Float64) -> Float64:
    return exp(-x * x)


def _check(q: QuadratureResult, value: Float64) raises:
    assert_equal(q.status, QuadratureStatus.converged)
    assert_true(abs(q.value - value) < 2e-12 * max(Float64(1), abs(value)))
    assert_true(q.error_estimate <= 1e-12 * max(Float64(1), abs(q.value)))
    assert_true(q.levels >= 4)
    assert_equal(q.evaluations, (12 << (q.levels - 1)) + 1)


def test_integrals_and_scalar_simd_grids() raises:
    var pi = Float64(3.141592653589793)
    var a = sinh_sinh(_bell)
    _check(a, sqrt(pi))
    assert_true(abs(a.value - 2 * exp_sinh(_bell).value) < 1e-12)

    def odd(x: Float64) -> Float64:
        return x / (1 + x * x) / (1 + x * x)

    _check(sinh_sinh(odd), 0)

    def laplace(x: Float64) -> Float64:
        return exp(-abs(x))

    # Split the kink independently for comparison at relaxed tolerance.
    var b = sinh_sinh(
        laplace,
        absolute_tolerance=1e-7,
        relative_tolerance=0,
        max_evaluations=98305,
    )
    assert_true(abs(b.value - 2) < 1e-7)
    assert_equal(b.status, QuadratureStatus.converged)
    comptime for width in [1, 2, 4, 8]:
        var y = sinh_sinh[width](_Bell())
        assert_equal(y.evaluations, a.evaluations)
        _check(y, sqrt(pi))
        _check(sinh_sinh[width](_Cauchy()), pi)


def test_shift_scale_and_asymmetry() raises:
    for s in [Float64(0.125), Float64(2), Float64(10000)]:

        def shifted(x: Float64) {s} -> Float64:
            var u = (x - 17) / s
            return exp(-u * u) / s

        _check(
            sinh_sinh(shifted, center=17, scale=s),
            sqrt(Float64(3.141592653589793)),
        )

    def asym(x: Float64) -> Float64:
        return (1 + x / (1 + x * x)) * exp(-x * x)

    _check(sinh_sinh(asym, center=0.25), sqrt(Float64(3.141592653589793)))


def test_partial_level_retains_last_grid() raises:
    for budget in [
        0,
        1,
        7,
        12,
        13,
        14,
        24,
        25,
        26,
        48,
        49,
        96,
        97,
        145,
        192,
        193,
        194,
        769,
    ]:
        var calls = 0

        def count(x: Float64) {mut calls} -> Float64:
            calls += 1
            return _bell(x)

        var a = sinh_sinh(count, max_evaluations=budget)
        assert_equal(calls, a.evaluations)
        assert_true(calls <= budget)
        if a.status == QuadratureStatus.exhausted:
            assert_equal(calls, budget)
            if a.levels:
                var complete = sinh_sinh(
                    _bell, max_evaluations=(12 << (a.levels - 1)) + 1
                )
                assert_equal(a.value, complete.value)
                assert_equal(a.error_estimate, complete.error_estimate)
            else:
                assert_equal(a.value, 0)
                assert_equal(a.error_estimate, inf[.float64]())
        else:
            assert_equal(a.status, QuadratureStatus.converged)
        comptime for width in [1, 2, 4, 8]:
            var b = sinh_sinh[width](_Bell(), max_evaluations=budget)
            assert_equal(b.status, a.status)
            assert_equal(b.evaluations, a.evaluations)
            assert_equal(b.levels, a.levels)
            assert_true(abs(a.value - b.value) < 1e-13)


def test_unresolved_tail_zero_and_roundoff() raises:
    def divergent(x: Float64) -> Float64:
        return 1 / sqrt(1 + x * x)

    var r = sinh_sinh(divergent)
    assert_equal(r.status, QuadratureStatus.unresolved_tail)
    assert_true(r.error_estimate > 1)

    def zero(x: Float64) -> Float64:
        return 0

    var z = sinh_sinh(zero)
    assert_equal(z.status, QuadratureStatus.sampled_zero)
    assert_equal(z.value, 0)
    assert_equal(z.error_estimate, inf[.float64]())
    var tiny = sinh_sinh(_bell, absolute_tolerance=1e-30, relative_tolerance=0)
    assert_equal(tiny.status, QuadratureStatus.resolution_limit)
    var shifted = sinh_sinh(_bell, center=1e40, scale=1)
    assert_equal(shifted.status, QuadratureStatus.resolution_limit)
    assert_equal(shifted.evaluations, 0)


def test_invalid_options_and_bad_samples() raises:
    var calls = 0

    def fail(x: Float64) {mut calls} -> Float64:
        calls += 1
        return inf[.float64]() if calls == 4 else 0

    with assert_raises(error=QuadratureError.nonfinite_input):
        _ = sinh_sinh(fail, center=nan[.float64]())
    with assert_raises(error=QuadratureError.invalid_scale):
        _ = sinh_sinh(fail, scale=0)
    with assert_raises(error=QuadratureError.invalid_tolerance):
        _ = sinh_sinh(fail, absolute_tolerance=0, relative_tolerance=0)
    with assert_raises(error=QuadratureError.invalid_budget):
        _ = sinh_sinh(fail, max_evaluations=-1)
    assert_equal(calls, 0)
    with assert_raises(error=QuadratureError.nonfinite_evaluation):
        _ = sinh_sinh(fail)
    assert_equal(calls, 4)
    with assert_raises(error=QuadratureError.nonfinite_evaluation):
        _ = sinh_sinh[8](_Fail())
    with assert_raises(error=QuadratureError.arithmetic_failure):
        _ = sinh_sinh(_bell, scale=1e300)


@fieldwise_init
struct _ScaledBell(SIMDIntegrand):
    var amplitude: Float64

    def evaluate[w: Int](self, x: SIMD[.float64, w]) -> SIMD[.float64, w]:
        return exp(-x * x) * self.amplitude


def test_extreme_amplitudes_and_mixed_reductions() raises:
    for amplitude in [
        Float64(1e-300),
        Float64(1e-281),
        Float64(1e275),
        Float64(1e300),
    ]:
        comptime for w in [1, 2, 4, 8]:
            var q = sinh_sinh[w](_ScaledBell(amplitude), absolute_tolerance=0)
            assert_equal(q.status, QuadratureStatus.converged)
            assert_true(abs(q.value / amplitude - 1.772453850905516) < 2e-13)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
