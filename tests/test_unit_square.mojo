"""Interior square grids, polynomial moments, call order and work limits."""

from std.collections import Set
from std.math import abs, exp, inf, isfinite, nan, pi, sin, sqrt
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from std.sys import simd_width_of
from datastructures import (
    QuadratureError as Failure,
    QuadratureStatus as Status,
    SIMDSquareIntegrand,
    integrate_unit_square,
)


def test_constant_extremes_and_zero() raises:
    for c in [
        Float64(7),
        -0.5,
        Float64.max_finite,
        -Float64.max_finite,
        bitcast[.float64](UInt64(1)),
    ]:

        def constant(x: Float64, y: Float64) {c} -> Float64:
            return c

        var r = integrate_unit_square(constant)
        assert_equal(r.value, c)
        assert_equal(r.status, Status.converged)
        assert_equal(r.levels, 3)
        assert_equal(r.evaluations, 49)
        assert_true(r.error_estimate >= 0 and isfinite(r.error_estimate))

    def zero(x: Float64, y: Float64) -> Float64:
        return 0

    var u = integrate_unit_square(zero)
    assert_equal(u.value, 0)
    assert_equal(u.status, Status.sampled_zero)
    assert_equal(u.error_estimate, inf[.float64]())


def test_separable_moments_and_smooth_integral() raises:
    for i in range(10):
        for j in range(10):

            def monomial(x: Float64, y: Float64) {i, j} -> Float64:
                var z = Float64(1)
                for _ in range(i):
                    z *= x
                for _ in range(j):
                    z *= y
                return z

            var r = integrate_unit_square(monomial)
            var exact = Float64(1) / Float64((i + 1) * (j + 1))
            assert_true(abs(r.value - exact) < 2e-14)
            assert_equal(r.status, Status.converged)
            assert_equal(r.evaluations, ((1 << r.levels) - 1) ** 2)

    def smooth(x: Float64, y: Float64) -> Float64:
        return exp(x) * sin(pi * y)

    var s = integrate_unit_square(smooth)
    assert_true(abs(s.value - 2 * (exp(Float64(1)) - 1) / pi) < 2e-13)
    assert_equal(s.status, Status.converged)


def test_grid_reuse_budget_and_order() raises:
    for budget in [0, 1, 8, 9, 47, 48, 49, 224, 225, 960, 961, 3969, 16129]:
        var xs = List[Float64]()
        var ys = List[Float64]()

        def trace(x: Float64, y: Float64) {mut xs, mut ys} -> Float64:
            xs.append(x)
            ys.append(y)
            return sqrt(x) * sqrt(y)

        var r = integrate_unit_square(
            trace,
            absolute_tolerance=1e-14,
            relative_tolerance=0,
            max_evaluations=budget,
        )
        var level = 0
        while level < 7 and ((1 << (level + 1)) - 1) ** 2 <= budget:
            level += 1
        var count = ((1 << level) - 1) ** 2
        assert_equal(r.levels, level)
        assert_equal(r.evaluations, count)
        assert_equal(len(xs), count)
        assert_equal(len(ys), count)
        assert_equal(r.status, Status.exhausted)
        if level < 2:
            assert_equal(r.error_estimate, inf[.float64]())
        if not count:
            assert_equal(r.value, 0)
            continue
        assert_equal(xs[0], 0.5)
        assert_equal(ys[0], 0.5)
        var seen = Set[Int]()
        for k in range(count):
            assert_true(0 < xs[k] and xs[k] < 1 and 0 < ys[k] and ys[k] < 1)
            var key = Int(xs[k] * 100000) * 100000 + Int(ys[k] * 100000)
            assert_true(key not in seen)
            seen.add(key)
        if level >= 2:
            assert_true(xs[1] < 0.5 and ys[1] < 0.5)
            assert_equal(xs[1], xs[2])
            assert_equal(ys[2], 0.5)
            assert_equal(xs[4], 0.5)
            assert_equal(ys[4], ys[1])
    var limited = integrate_unit_square(trace_constant, max_levels=2)
    assert_equal(limited.levels, 2)
    assert_equal(limited.evaluations, 9)
    assert_equal(limited.status, Status.exhausted)


def trace_constant(x: Float64, y: Float64) -> Float64:
    return 3


def test_nested_moments_and_runtime_budget() raises:
    # Each one-dimensional rule integrates at least degree side.
    # Pin a nearly impossible tolerance to reach the requested grid.
    for l in range(1, 8):
        var side = (1 << l) - 1
        for k in [1, side // 2, side]:

            def power(x: Float64, y: Float64) {k} -> Float64:
                var v = Float64(1)
                for _ in range(k):
                    v *= x * y
                return v

            var r = integrate_unit_square(
                power,
                max_levels=l,
                absolute_tolerance=1e-30,
                relative_tolerance=0,
            )
            var exact = Float64(1) / Float64((k + 1) * (k + 1))
            assert_true(abs(r.value - exact) < 2e-14)
            assert_equal(r.evaluations, side * side)
            assert_equal(r.levels, l)

    def jump(x: Float64, y: Float64) -> Float64:
        return 1 if x + y < 0.7 else 0

    var u = integrate_unit_square(jump)
    assert_equal(u.status, Status.exhausted)
    assert_true(abs(u.value - 0.245) < 0.002)
    assert_true(u.error_estimate > 1e-12)


def test_extreme_reflected_values() raises:
    var peak = Float64.max_finite

    def reflected(x: Float64, y: Float64) {peak} -> Float64:
        if x == 0.5:
            return 1
        return -peak if x < 0.5 else peak

    var r = integrate_unit_square(reflected, max_levels=2)
    # The outer columns cancel exactly, leaving the central Fejér
    # weight 1/3 of the 3-point rule, even at this exponent gap.
    assert_true(abs(r.value - Float64(1) / 3) < 1e-15)
    assert_equal(r.evaluations, 9)
    assert_equal(r.status, Status.exhausted)


def test_cancellation_and_resolution() raises:
    def antisymmetric(x: Float64, y: Float64) -> Float64:
        return x - y

    var z = integrate_unit_square(antisymmetric)
    assert_equal(z.value, 0)
    assert_equal(z.status, Status.converged)
    assert_true(z.error_estimate > 0)
    var strict = integrate_unit_square(
        trace_constant, absolute_tolerance=1e-20, relative_tolerance=0
    )
    assert_equal(strict.status, Status.resolution_limit)
    assert_true(strict.error_estimate > 1e-20)


struct Smooth(SIMDSquareIntegrand):
    def __init__(out self):
        pass

    def evaluate[
        w: Int
    ](self, x: SIMD[.float64, w], y: SIMD[.float64, w]) -> SIMD[.float64, w]:
        return exp(x * y) + x * y


struct Broken(SIMDSquareIntegrand):
    def __init__(out self):
        pass

    def evaluate[
        w: Int
    ](self, x: SIMD[.float64, w], y: SIMD[.float64, w]) -> SIMD[.float64, w]:
        return (y.gt(0.9)).select(SIMD[.float64, w](inf[.float64]()), x)


def test_widths_and_tails() raises:
    def smooth(x: Float64, y: Float64) -> Float64:
        return exp(x * y) + x * y

    for budget in [0, 1, 9, 49, 225, 961, 16129]:
        var baseline = integrate_unit_square(smooth, max_evaluations=budget)
        comptime for w in [1, 2, 4, 8, simd_width_of[Float64]()]:
            var r = integrate_unit_square[w](Smooth(), max_evaluations=budget)
            assert_equal(r.status, baseline.status)
            assert_equal(r.levels, baseline.levels)
            assert_equal(r.evaluations, baseline.evaluations)
            assert_true(abs(r.value - baseline.value) < 5e-14)
    comptime for w in [1, 2, 4, 8]:
        with assert_raises(error=Failure.nonfinite_evaluation):
            _ = integrate_unit_square[w](Broken())


def test_validation_and_nonfinite_order() raises:
    var calls = 0

    def counter(x: Float64, y: Float64) {mut calls} -> Float64:
        calls += 1
        return 1

    for bad in [Float64(-1), nan[.float64](), inf[.float64]()]:
        with assert_raises(error=Failure.invalid_tolerance):
            _ = integrate_unit_square(counter, absolute_tolerance=bad)
    with assert_raises(error=Failure.invalid_tolerance):
        _ = integrate_unit_square(counter, relative_tolerance=1.1)
    with assert_raises(error=Failure.invalid_tolerance):
        _ = integrate_unit_square(
            counter, absolute_tolerance=0, relative_tolerance=0
        )
    with assert_raises(error=Failure.invalid_budget):
        _ = integrate_unit_square(counter, max_evaluations=-1)
    for k in [0, 8]:
        with assert_raises(error=Failure.invalid_budget):
            _ = integrate_unit_square(counter, max_levels=k)
    assert_equal(calls, 0)
    for target in [1, 3, 9, 10, 49]:
        var used = 0

        def fail(x: Float64, y: Float64) {mut used, target} -> Float64:
            used += 1
            return nan[.float64]() if used == target else x + y

        with assert_raises(error=Failure.nonfinite_evaluation):
            _ = integrate_unit_square(fail)
        assert_equal(used, target)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
