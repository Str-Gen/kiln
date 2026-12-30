"""Rosenbrock controller history, retry counts and termination."""

from std.testing import TestSuite, assert_true, assert_raises, assert_equal
from std.math import exp, inf, isfinite
from std.memory import bitcast
from datastructures import StiffStepper, StepStatus, StepError, ControlledStep
from rosenbrock_model import jac, decay, solution, constant, zero_jac


def test_rejection_and_accounting() raises:
    var initial: List[Float64] = [1, -2, 3, 7]
    var solver = StiffStepper[4](0, initial)
    var derivatives = 0
    var factors = 0

    def system(
        t: Float64, y: List[Float64], mut dy: List[Float64]
    ) {mut derivatives}:
        derivatives += 1
        decay(t, y, dy)

    def matrix(
        t: Float64,
        y: List[Float64],
        mut j: List[Float64],
        mut ft: List[Float64],
    ) {mut factors}:
        factors += 1
        jac(t, y, j, ft)

    var copy = solver.copy()
    var rejected = solver.controlled_step(system, matrix, 1, max_retries=0)
    assert_equal(rejected.status, StepStatus.exhausted)
    assert_equal(rejected.attempts, 1)
    assert_equal(rejected.evaluations, 6)
    assert_equal(rejected.step, 1.0)
    assert_equal(rejected.next_step, Float64(0.2))
    assert_true(rejected.error_ratio > 1)
    assert_equal(solver.time(), 0.0)
    for i in range(len(solver)):
        assert_equal(solver.state()[i], initial[i])
    with assert_raises(error=StepError.no_trial()):
        solver.accept()
    with assert_raises(error=StepError.no_trial()):
        _ = solver.stage(6)
    var accepted = solver.controlled_step(system, matrix, rejected.next_step)
    assert_equal(accepted.status, StepStatus.accepted)
    assert_true(accepted.attempts >= 2)
    assert_equal(factors, 1 + accepted.attempts)
    assert_equal(derivatives, 6 * factors)
    assert_equal(accepted.evaluations, derivatives - 6)
    assert_true(0 < accepted.next_step and accepted.next_step <= accepted.step)
    assert_equal(solver.time(), accepted.step)
    assert_equal(accepted.error_ratio, solver.rms_error(1e-8, 1e-8))
    var all_at_once = copy.controlled_step(decay, jac, 1)
    assert_equal(all_at_once.attempts, factors)
    assert_equal(all_at_once.next_step, accepted.next_step)
    for i in range(len(solver)):
        assert_equal(copy.state()[i], solver.state()[i])
    with assert_raises(error=StepError.no_trial()):
        solver.accept()


def prescribe(
    mut a: StiffStepper, h: Float64, err: Float64, atol: Float64 = 1
) raises -> ControlledStep:
    # I - hJ/4 is identity. All stages except the correction are zero.
    var calls = 0

    def system(
        t: Float64, x: List[Float64], mut dx: List[Float64]
    ) {mut calls, h, err, atol}:
        calls += 1
        dx[0] = 4 * err * atol / h if calls == 6 else 0

    return a.controlled_step(
        system,
        zero_jac,
        h,
        absolute_tolerance=atol,
        relative_tolerance=0,
        max_retries=0,
    )


def test_proposals_and_history() raises:
    var initial: List[Float64] = [0]
    var a = StiffStepper(0, initial)
    var first = prescribe(a, 1, 1)
    assert_equal(first.status, StepStatus.accepted)
    assert_equal(first.error_ratio, 1.0)
    assert_true(abs(first.next_step - 0.9) < 1e-15)
    var b = a.copy()
    var c = a.copy()
    var d = a.copy()
    var e = a.copy()
    var second = prescribe(a, 0.0625, 0.25)
    # Predictor (1/h)*sqrt(error)/0.9 saturates at 5.
    assert_equal(second.next_step, Float64(0.0625) / 5)
    b.reset_controller()
    var fresh = prescribe(b, 0.0625, 0.25)
    assert_true(fresh.next_step > fresh.step)
    # Changing tolerance or direction starts a new feedback history.
    assert_equal(prescribe(c, 0.0625, 0.25, 2).next_step, fresh.next_step)
    assert_equal(prescribe(d, -0.0625, 0.25).next_step, -fresh.next_step)
    _ = e.rosenbrock4(constant, zero_jac, 0.25)
    assert_equal(prescribe(e, 0.0625, 0.25).next_step, fresh.next_step)
    var rejected = prescribe(a, 1, 16)
    assert_equal(rejected.status, StepStatus.exhausted)
    assert_true(abs(rejected.next_step - 0.45) < 1e-15)
    assert_equal(prescribe(a, 0.5, 0).next_step, Float64(0.5))
    assert_equal(prescribe(a, 0.5, 0).next_step, Float64(3))
    assert_equal(prescribe(a, -0.5, 0).next_step, Float64(-3))


def test_resolution_and_invalid_arguments() raises:
    var initial: List[Float64] = [1]
    var tiny = bitcast[.float64](UInt64(1))
    for sign in [Float64(1), Float64(-1)]:
        var start = sign * Float64(9007199254740992)
        var a = StiffStepper(start, initial)
        var limit = a.controlled_step(
            decay, jac, 2 * sign, absolute_tolerance=tiny, relative_tolerance=0
        )
        assert_equal(limit.status, StepStatus.resolution_limit)
        assert_equal(limit.attempts, 1)
        assert_equal(limit.next_step, 0.0)
        assert_equal(a.time(), start)
        assert_equal(a.state()[0], 1.0)
        with assert_raises(error=StepError.no_progress()):
            _ = a.controlled_step(decay, jac, sign)
        var q = a.controlled_step(
            decay,
            jac,
            16 * sign,
            absolute_tolerance=tiny,
            relative_tolerance=0,
            max_retries=0,
        )
        assert_true(q.next_step * sign > 0 and q.next_step * sign < 16)
        assert_true(a.time() + q.next_step != a.time())
    var b = StiffStepper(0, initial)
    for budget in [-1, Int.max // 6, Int.max]:
        _ = b.rosenbrock_trial(decay, jac, 1)
        with assert_raises(error=StepError.invalid_budget()):
            _ = b.controlled_step(decay, jac, 1, max_retries=budget)
        with assert_raises(error=StepError.no_trial()):
            b.accept()
    with assert_raises(error=StepError.invalid_step()):
        _ = b.controlled_step(decay, jac, 0)
    with assert_raises(error=StepError.invalid_tolerance()):
        _ = b.controlled_step(decay, jac, 1, relative_tolerance=2)
    for h in [tiny, Float64(1e308)]:
        var t = StiffStepper(0, initial)
        var report = t.controlled_step(constant, zero_jac, h)
        assert_equal(report.status, StepStatus.accepted)
        assert_true(isfinite(report.next_step) and report.next_step > 0)
        assert_equal(t.time(), h)


def test_failed_retry_keeps_old_state() raises:
    var initial: List[Float64] = [1]
    var a = StiffStepper(0, initial)
    var calls = 0

    def system(t: Float64, x: List[Float64], mut dx: List[Float64]) {mut calls}:
        calls += 1
        decay(t, x, dx)
        if calls == 8:
            dx[0] = inf[.float64]()

    with assert_raises(error=StepError.invalid_derivative(2)):
        _ = a.controlled_step(system, jac, 1)
    assert_equal(calls, 8)
    assert_equal(a.time(), 0.0)
    assert_equal(a.state()[0], 1.0)
    with assert_raises(error=StepError.no_trial()):
        _ = a.estimate()
    assert_equal(
        a.controlled_step(decay, jac, 0.001).status, StepStatus.accepted
    )


def test_stiff_equation_and_backward_clock() raises:
    def system(t: Float64, y: List[Float64], mut dy: List[Float64]):
        dy[0] = -1000 * (y[0] - t) + 1
        dy[1] = -y[1] + t

    def jacobian(
        t: Float64,
        y: List[Float64],
        mut j: List[Float64],
        mut ft: List[Float64],
    ):
        j[0] = -1000
        j[1] = 0
        j[2] = 0
        j[3] = -1
        ft[0] = 1000
        ft[1] = 1

    var initial: List[Float64] = [1, 2]
    var a = StiffStepper[2](0, initial)
    var h = Float64(0.5)
    for _ in range(500):
        var r = a.controlled_step(system, jacobian, h, max_retries=16)
        assert_equal(r.status, StepStatus.accepted)
        var t = a.time()
        assert_true(abs(a.state()[0] - (t + exp(-1000 * t))) < 2e-7)
        assert_true(abs(a.state()[1] - solution(0, 2, t)) < 2e-7)
        if t >= 1:
            break
        h = min(1 - t, r.next_step)
    assert_equal(a.time(), 1.0)
    var back = StiffStepper(0, initial)
    var report = back.controlled_step(decay, jac, -1)
    assert_equal(report.status, StepStatus.accepted)
    assert_true(report.step < 0 and report.next_step < 0)
    for i in range(2):
        assert_true(
            abs(back.state()[i] - solution(i, initial[i], back.time())) < 1e-8
        )


def test_repeated_control_all_widths_and_tiny_feedback() raises:
    for n in [1, 7, 17]:
        var v = List[Float64](length=n, fill=1)
        comptime for w in [1, 2, 4, 8, 16]:
            var a = StiffStepper(0, v)
            var b = StiffStepper[w](0, v)
            var h = Float64(0.125)
            for _ in range(24):
                var p = a.controlled_step(decay, jac, h)
                var q = b.controlled_step(decay, jac, h)
                assert_equal(q.status, StepStatus.accepted)
                assert_equal(q.error_ratio, p.error_ratio)
                assert_equal(q.next_step, p.next_step)
                assert_equal(q.evaluations, p.evaluations)
                assert_equal(a.time(), b.time())
                for j in range(n):
                    assert_equal(b.state()[j], a.state()[j])
                h = p.next_step
    var initial: List[Float64] = [0]
    var t = StiffStepper(-1, initial)
    _ = prescribe(t, 1, 0)
    var r = prescribe(t, 1e-160, 1e-320)
    assert_true(r.error_ratio > 0 and r.error_ratio * r.error_ratio == 0)
    # sqrt(error / sqrt(.01))/h is approximately sqrt(10).
    assert_true(r.next_step / r.step > 0.28 and r.next_step / r.step < 0.29)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
