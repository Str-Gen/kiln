"""Rosenbrock dense snapshots, cubic differentiation and lifetime."""

from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from std.math import nan, inf, nextafter
from std.memory import bitcast
from datastructures import (
    StiffStepper,
    StepStatus,
    StepError,
    RosenbrockDenseStep,
)
from rosenbrock_model import jac, decay, solution, constant, zero_jac


def snapshot() raises -> RosenbrockDenseStep:
    var initial: List[Float64] = [1, -2, 3]
    var a = StiffStepper(0, initial)
    with assert_raises(error=StepError.no_interval()):
        _ = RosenbrockDenseStep(a)
    _ = a.rosenbrock_trial(decay, jac, 0.0625)
    var trial = RosenbrockDenseStep(a)
    assert_equal(trial.start_time(), Float64(0))
    assert_equal(trial.end_time(), Float64(0.0625))
    assert_equal(len(trial), 3)
    for i in range(3):
        assert_equal(trial.component(0, i), initial[i])
        assert_equal(trial.component(0.0625, i), a.trial_state()[i])
    a.accept()
    var committed = RosenbrockDenseStep(a)
    for k in range(9):
        var t = Float64(k) / 128
        assert_equal(trial.value(t), committed.value(t))
        assert_equal(trial.derivative(t), committed.derivative(t))
    _ = a.rosenbrock_trial(decay, jac, 0.1)
    a.discard()
    with assert_raises(error=StepError.no_interval()):
        _ = RosenbrockDenseStep(a)
    assert_equal(
        a.controlled_step(decay, jac, 1, max_retries=0).status,
        StepStatus.exhausted,
    )
    with assert_raises(error=StepError.no_interval()):
        _ = RosenbrockDenseStep(a)
    var r = a.controlled_step(decay, jac, 0.001)
    assert_equal(r.status, StepStatus.accepted)
    assert_equal(RosenbrockDenseStep(a).end_time(), a.time())
    return trial^


def test_independence_and_bounds() raises:
    var p = snapshot()
    var q = p.copy()
    var samples = q.value(0.025)
    samples[0] = 100
    assert_true(abs(p.component(0.025, 0) - solution(0, 1, 0.025)) < 1e-6)
    assert_equal(q.value(0.025), p.value(0.025))
    for bad in [
        Float64(-0.25),
        nextafter(p.end_time(), Float64(1)),
        nan[.float64](),
        inf[.float64](),
    ]:
        with assert_raises(error=StepError.outside_interval()):
            _ = q.value(bad)
        with assert_raises(error=StepError.outside_interval()):
            _ = q.derivative(bad)
        with assert_raises(error=StepError.outside_interval()):
            _ = q.component(bad, 0)
        with assert_raises(error=StepError.index_out_of_bounds()):
            _ = q.component(bad, -1)
        with assert_raises(error=StepError.index_out_of_bounds()):
            _ = q.component_derivative(bad, len(q))


def test_forward_and_reverse_convergence() raises:
    var x: List[Float64] = [1, 2, -1]
    var a = StiffStepper[4](0, x)
    for sign in [Float64(-1), Float64(1)]:
        var prev = Float64(0)
        var slope = Float64(0)
        for k in [32, 64, 128, 256]:
            var h = sign / Float64(k)
            _ = a.rosenbrock_trial(decay, jac, h)
            var p = RosenbrockDenseStep(a)
            var peak = Float64(0)
            var rate = Float64(0)
            for j in range(9):
                var t = h * Float64(j) / 8
                for i in range(3):
                    var y = solution(i, x[i], t)
                    peak = max(peak, abs(p.component(t, i) - y))
                    rate = max(
                        rate,
                        abs(
                            p.component_derivative(t, i)
                            - (t - Float64(i + 1) * y)
                        ),
                    )
            if k > 32:
                assert_true(prev / peak > 12)
                assert_true(slope / rate > 6)
            prev = peak
            slope = rate
            a.discard()


def test_prescribed_values_and_cubic_derivative() raises:
    var a = snapshot()
    var dt = (a.end_time() - a.start_time()) / 32
    # Symmetric four-point differences differentiate every cubic exactly.
    for i in range(len(a)):
        for k in range(2, 31):
            var t = dt * Float64(k)
            var diff = 8 * (a.component(t + dt, i) - a.component(t - dt, i)) - (
                a.component(t + 2 * dt, i) - a.component(t - 2 * dt, i)
            )
            assert_true(
                abs(diff / (12 * dt) - a.component_derivative(t, i)) < 2e-12
            )


def test_all_widths_and_tails() raises:
    for n in [1, 3, 7, 8, 15, 16, 17, 31, 32, 33]:
        var x = List[Float64](length=n, fill=1)
        var a = StiffStepper(0, x)
        _ = a.rosenbrock4(decay, jac, -0.0625)
        var scalar = RosenbrockDenseStep(a)
        comptime for w in [1, 2, 4, 8, 16]:
            var b = StiffStepper[w](0, x)
            _ = b.rosenbrock4(decay, jac, -0.0625)
            var p = RosenbrockDenseStep(b)
            for k in range(9):
                var t = -Float64(k) / 128
                var yy = p.value[w](t)
                var dy = p.derivative[w](t)
                assert_equal(yy, scalar.value(t))
                assert_equal(dy, scalar.derivative(t))
                for i in range(n):
                    assert_equal(yy[i], p.component(t, i))
                    assert_equal(dy[i], p.component_derivative(t, i))


def test_extreme_clocks_constant_and_overflow() raises:
    var x: List[Float64] = [-0.0, 1.79e308, -1.79e308]
    for h in [Float64(1e308), -Float64(1e308), bitcast[.float64](UInt64(1))]:
        var a = StiffStepper(0, x)
        _ = a.rosenbrock4(constant, zero_jac, h)
        var p = RosenbrockDenseStep(a)
        assert_equal(
            bitcast[.uint64](p.component(0, 0)), bitcast[.uint64](x[0])
        )
        for i in range(3):
            assert_equal(p.component(h, i), a.state()[i])
            assert_equal(p.component(h / 2, i), x[i])
            assert_equal(p.component_derivative(h / 2, i), Float64(0))
    var calls = 0

    def impulse(
        t: Float64, y: List[Float64], mut dy: List[Float64]
    ) {mut calls}:
        calls += 1
        dy[0] = (
            Float64(4e307) if calls
            == 4 else Float64(-1.17089089320616e308) if calls
            == 5 else 0
        )

    var initial: List[Float64] = [0]
    var step = StiffStepper(0, initial)
    _ = step.rosenbrock_trial(impulse, zero_jac, 1)
    with assert_raises(error=StepError.arithmetic_failure()):
        _ = RosenbrockDenseStep(step)
    step.accept()
    assert_equal(step.time(), 1.0)


def test_slope_cancellation_before_dividing() raises:
    for h in [Float64(1), Float64(4)]:
        var x: List[Float64] = [0, 0]
        var calls = 0

        def rates(
            t: Float64, y: List[Float64], mut dy: List[Float64]
        ) {mut calls, h}:
            calls += 1
            dy[0] = 0
            dy[1] = 1
            if calls == 4:
                dy[0] = Float64(2.8e307) / h
            elif calls == 5:
                dy[0] = Float64(-8.19623625244312e307) / h
            elif calls == 6:
                dy[0] = Float64(-1.5423513801861952e308) / h

        var a = StiffStepper[2](0, x)
        _ = a.rosenbrock4(rates, zero_jac, h)
        var p = RosenbrockDenseStep(a)
        # At u=1, slope = (right-left-C-D)/h. Adding -D to
        # the endpoint difference first overflows, yet the sum fits.
        var slope = p.derivative[2](h)
        var wanted = (
            (-0.687886036105895 + 7.992771707568823 - 24.76722511418386) * 7
            - 10
        ) / h
        assert_true(abs(slope[0] / Float64(1e306) - wanted) < 1e-11)
        assert_equal(slope[0], p.component_derivative(h, 0))
        assert_true(abs(slope[1] - 1) < 1e-12)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
