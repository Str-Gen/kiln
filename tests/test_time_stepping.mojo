"""Analytic and state-machine checks for native time stepping."""

from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from std.math import exp, sin, cos, inf, nan, ldexp
from std.memory import bitcast
from datastructures import (
    Dopri5,
    StepError,
)


def decay(t: Float64, y: List[Float64], mut dy: List[Float64]):
    for i in range(len(y)):
        dy[i] = -y[i]


def oscillator(t: Float64, y: List[Float64], mut dy: List[Float64]):
    dy[0] = y[1]
    dy[1] = -y[0]


def test_dopri_trial_orders_and_state() raises:
    var initial: List[Float64] = [1]
    var stepper = Dopri5(0, initial)
    initial[0] = 9
    var prev = Float64(1)
    var error = Float64(1)
    for k in range(1, 7):
        var h = ldexp(Float64(1), Int32(-k))
        assert_equal(stepper.trial(decay, h), 7)
        assert_equal(stepper.time(), Float64(0))
        assert_equal(stepper.state()[0], Float64(1))
        assert_equal(stepper.trial_time(), h)
        var high = abs(stepper.trial_state()[0] - exp(-h))
        var local = abs(stepper.estimate()[0])
        if k > 1:
            assert_true(high < prev / 50 and high > prev / 100)
            assert_true(local < error / 28 and local > error / 45)
        prev = high
        error = local
    var next_value = stepper.trial_state()[0]
    var copy = stepper.copy()
    stepper.accept()
    assert_equal(stepper.time(), Float64(1) / 64)
    assert_equal(stepper.state()[0], next_value)
    assert_equal(copy.time(), Float64(0))
    assert_equal(copy.trial_state()[0], next_value)
    with assert_raises(error=StepError.no_trial()):
        stepper.accept()
    with assert_raises(error=StepError.no_trial()):
        _ = stepper.estimate()


def test_dopri_coupled_forward_and_backward() raises:
    var start: List[Float64] = [1, 0]
    for sign in [-1, 1]:
        var previous = Float64(1)
        for n in [4, 8, 16, 32, 64]:
            var a = Dopri5(0, start)
            var h = Float64(sign) / Float64(n)
            for i in range(n):
                assert_equal(
                    a.trial(oscillator, h, reuse_derivative=True),
                    7 if i == 0 else 6,
                )
                a.accept()
            var t = Float64(sign)
            assert_equal(a.time(), t)
            var e = max(abs(a.state()[0] - cos(t)), abs(a.state()[1] + sin(t)))
            assert_true(e < previous / 22)
            previous = e
        assert_true(previous < 5e-13)


def test_dopri_samples_and_derivative_reuse() raises:
    var times = List[Float64]()

    def forcing(
        t: Float64, y: List[Float64], mut dy: List[Float64]
    ) {mut times}:
        times.append(t)
        dy[0] = t * t * t * t
        dy[1] = 7

    var start: List[Float64] = [0, -2]
    var a = Dopri5(0, start)
    assert_equal(a.trial(forcing, 1), 7)
    var expected: List[Float64] = [0, 0.2, 0.3, 0.8, Float64(8) / 9, 1, 1]
    assert_equal(times, expected)
    assert_true(abs(a.trial_state()[0] - 0.2) < 1e-14)
    assert_true(abs(a.estimate()[0]) > 1e-6)
    assert_equal(a.trial_state()[1], Float64(5))
    assert_equal(a.estimate()[1], Float64(0))
    a.accept()
    assert_equal(a.trial(forcing, -1, reuse_derivative=True), 6)
    assert_equal(len(times), 13)
    assert_true(abs(a.trial_state()[0]) < 2e-14)
    assert_equal(a.trial_state()[1], Float64(-2))
    assert_equal(a.trial(decay, 0.25), 7)
    assert_true(abs(a.trial_state()[1] - 5 * exp(Float64(-0.25))) < 1e-6)


def test_dopri_inputs_and_clock_stalls() raises:
    var x: List[Float64] = [1]
    var empty = List[Float64]()
    with assert_raises(error=StepError.empty_state()):
        _ = Dopri5(0, empty)
    var a = Dopri5(1, x)
    var peak = bitcast[.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    for bad in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises(error=StepError.nonfinite_input()):
            _ = Dopri5(bad, x)
        x[0] = bad
        with assert_raises(error=StepError.nonfinite_input()):
            _ = Dopri5(0, x)
        x[0] = 1
        with assert_raises(error=StepError.invalid_step()):
            _ = a.trial(decay, bad)
    with assert_raises(error=StepError.invalid_step()):
        _ = a.trial(decay, 0)
    with assert_raises(error=StepError.no_progress()):
        _ = a.trial(decay, ldexp(Float64(1), -55))
    var extreme = Dopri5(peak, x)
    with assert_raises(error=StepError.arithmetic_failure()):
        _ = extreme.trial(decay, peak)

    def huge(t: Float64, y: List[Float64], mut dy: List[Float64]) {peak}:
        dy[0] = peak

    with assert_raises(error=StepError.arithmetic_failure()):
        _ = a.trial(huge, 10)
    assert_equal(a.state()[0], Float64(1))


def test_dopri_failed_stages_are_discarded() raises:
    var start: List[Float64] = [1, -1]
    var a = Dopri5(0, start)
    for stage in range(1, 8):
        for fault in range(3):
            var calls = 0

            def broken(
                t: Float64, y: List[Float64], mut dy: List[Float64]
            ) {stage, fault, mut calls}:
                calls += 1
                if calls == stage:
                    if fault == 0:
                        dy.clear()
                    elif fault == 1:
                        dy[0] = 0
                    else:
                        dy[0] = 0
                        dy[1] = inf[.float64]()
                else:
                    decay(t, y, dy)

            _ = a.trial(decay, 0.1)
            with assert_raises(error=StepError.invalid_derivative(stage)):
                _ = a.trial(broken, 0.1)
            assert_equal(calls, stage)
            assert_equal(a.time(), Float64(0))
            assert_equal(a.state()[0], Float64(1))
            assert_equal(a.state()[1], Float64(-1))
            with assert_raises(error=StepError.no_trial()):
                _ = a.trial_state()
            with assert_raises(error=StepError.no_trial()):
                _ = a.trial_time()
            with assert_raises(error=StepError.no_trial()):
                a.accept()
            assert_equal(a.trial(decay, 0.1), 7)


def _tree_system(t: Float64, y: List[Float64], mut dy: List[Float64]):
    # Use one component per rooted tree through order five. Leaves
    # have rate one. Every other rate is the product over children.
    dy[0] = 1
    dy[1] = y[0]
    dy[2] = y[1]
    dy[3] = y[0] * y[0]
    dy[4] = y[2]
    dy[5] = y[3]
    dy[6] = y[1] * y[0]
    dy[7] = y[0] * y[0] * y[0]
    dy[8] = y[4]
    dy[9] = y[5]
    dy[10] = y[6]
    dy[11] = y[7]
    dy[12] = y[2] * y[0]
    dy[13] = y[3] * y[0]
    dy[14] = y[1] * y[1]
    dy[15] = y[1] * y[0] * y[0]
    dy[16] = y[0] * y[0] * y[0] * y[0]


def test_dopri_all_tree_moments_through_five() raises:
    var zeros = List[Float64](length=17, fill=0)
    var a = Dopri5(0, zeros)
    _ = a.trial(_tree_system, 1)
    var denominators = [
        1,
        2,
        6,
        3,
        24,
        12,
        8,
        4,
        120,
        60,
        40,
        20,
        30,
        15,
        20,
        10,
        5,
    ]
    for i in range(17):
        var exact = Float64(1) / Float64(denominators[i])
        var y = a.trial_state()[i]
        assert_true(abs(y - exact) < 2e-14)
        if i < 8:
            assert_true(abs(y - a.estimate()[i] - exact) < 2e-14)
    assert_true(abs(a.estimate()[8]) > 1e-6)


def test_dopri_uses_representable_endpoint() raises:
    var y: List[Float64] = [0]
    var t = ldexp(Float64(1), 53)
    var a = Dopri5(t, y)

    def constant(t: Float64, y: List[Float64], mut dy: List[Float64]):
        dy[0] = 1

    _ = a.trial(constant, 3)
    assert_equal(a.trial_time() - t, Float64(4))
    assert_equal(a.trial_state()[0], Float64(4))
    with assert_raises(error=StepError.no_progress()):
        _ = a.trial(constant, 0.5)
    with assert_raises(error=StepError.no_trial()):
        a.accept()
    assert_equal(a.time(), t)
    assert_equal(a.state()[0], Float64(0))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
