"""Analytic and state-machine checks for native time stepping."""

from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from std.math import exp, sin, cos, inf, nan, ldexp
from std.memory import bitcast
from datastructures import (
    VelocityVerlet,
    DenseStep,
    StepStatus,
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


def test_controlled_exhaustion_preserves_bits() raises:
    var start: List[Float64] = [1, -0.0, 0, 3]
    var t = Float64(-0.0)
    var a = Dopri5(t, start)
    var calls = 0

    def counted(
        t: Float64, y: List[Float64], mut dy: List[Float64]
    ) {mut calls}:
        calls += 1
        decay(t, y, dy)

    for budget in range(5):
        calls = 0
        var result = a.controlled_step(
            counted,
            4,
            absolute_tolerance=1e-22,
            relative_tolerance=0,
            max_retries=budget,
        )
        assert_equal(result.status, StepStatus.exhausted)
        assert_equal(result.attempts, budget + 1)
        assert_equal(result.evaluations, 7 + 6 * budget)
        assert_equal(result.evaluations, calls)
        assert_true(result.error_ratio > 1)
        assert_true(0 < result.next_step and result.next_step < result.step)
        assert_equal(bitcast[.uint64](a.time()), bitcast[.uint64](t))
        for i in range(len(start)):
            assert_equal(
                bitcast[.uint64](a.state()[i]), bitcast[.uint64](start[i])
            )
        with assert_raises(error=StepError.no_trial()):
            a.accept()
    calls = 0
    var ok = a.controlled_step(counted, 4, reuse_derivative=True)
    assert_equal(ok.status, StepStatus.accepted)
    assert_true(ok.attempts > 1)
    assert_equal(calls, 6 * ok.attempts)
    var manual = Dopri5(t, start)
    _ = manual.trial(decay, ok.step)
    assert_equal(a.time(), manual.trial_time())
    for i in range(len(start)):
        assert_equal(
            bitcast[.uint64](a.state()[i]),
            bitcast[.uint64](manual.trial_state()[i]),
        )


def test_controlled_acceptance_boundary() raises:
    var initial: List[Float64] = [1]
    var a = Dopri5(0, initial)
    _ = a.trial(decay, 0.5)
    var err = abs(a.estimate()[0])
    var reject = a.controlled_step(
        decay,
        0.5,
        absolute_tolerance=err / 2,
        relative_tolerance=0,
        max_retries=0,
    )
    assert_equal(reject.status, StepStatus.exhausted)
    assert_equal(reject.error_ratio, Float64(2))
    var exact = a.controlled_step(
        decay, 0.5, absolute_tolerance=err, relative_tolerance=0, max_retries=0
    )
    assert_equal(exact.status, StepStatus.accepted)
    assert_equal(exact.error_ratio, Float64(1))
    assert_equal(exact.next_step, Float64(0.5))
    assert_equal(a.time(), Float64(0.5))
    var zero: List[Float64] = [0]
    var flat = Dopri5(0, zero)
    var step = flat.controlled_step(decay, -0.125, absolute_tolerance=0)
    assert_equal(step.error_ratio, Float64(0))
    assert_true(abs(step.next_step + 0.5625) < 2e-15)
    assert_equal(flat.time(), Float64(-0.125))


def test_controlled_trajectory_and_budget() raises:
    var initial: List[Float64] = [1, 0]
    for sign in [-1, 1]:
        var a = Dopri5(0, initial)
        var h = Float64(sign) * 4
        var reached = False
        var accepted = List[Float64]()
        var evaluations = 0
        for i in range(256):
            var remain = Float64(sign) * 4 - a.time()
            if abs(h) > abs(remain):
                h = remain
            var previous = a.time()
            var result = a.controlled_step(
                oscillator,
                h,
                absolute_tolerance=1e-11,
                relative_tolerance=1e-11,
                reuse_derivative=True,
            )
            assert_equal(result.status, StepStatus.accepted)
            accepted.append(a.time())
            assert_true(result.error_ratio <= 1)
            assert_equal(result.step, a.time() - previous)
            assert_true(Float64(sign) * result.step > 0)
            assert_equal(result.evaluations, 6 * result.attempts + Int(i == 0))
            evaluations += result.evaluations
            assert_true(abs(a.state()[0] - cos(a.time())) < 6e-10)
            assert_true(abs(a.state()[1] + sin(a.time())) < 6e-10)
            h = result.next_step
            if a.time() == Float64(sign) * 4:
                reached = True
                break
        assert_true(reached)
        assert_true(evaluations > 6 * len(accepted) + 1)


def test_controlled_stalled_clock_and_invalid_inputs() raises:
    var x: List[Float64] = [1]
    var t = ldexp(Float64(1), 53)
    var a = Dopri5(t, x)
    var limit = a.controlled_step(
        decay, 2, absolute_tolerance=1e-12, relative_tolerance=0
    )
    assert_equal(limit.status, StepStatus.resolution_limit)
    assert_equal(limit.attempts, 1)
    assert_equal(limit.next_step, Float64(0))
    assert_equal(a.time(), t)
    assert_equal(a.state()[0], Float64(1))
    for tol in [Float64(-1), nan[.float64](), inf[.float64]()]:
        with assert_raises(error=StepError.invalid_tolerance()):
            _ = a.controlled_step(decay, 2, absolute_tolerance=tol)
        with assert_raises(error=StepError.invalid_tolerance()):
            _ = a.controlled_step(decay, 2, relative_tolerance=tol)
    with assert_raises(error=StepError.invalid_tolerance()):
        _ = a.controlled_step(
            decay, 2, absolute_tolerance=0, relative_tolerance=0
        )
    with assert_raises(error=StepError.invalid_tolerance()):
        _ = a.controlled_step(decay, 2, relative_tolerance=2)
    for k in [-1, Int.max]:
        with assert_raises(error=StepError.invalid_budget()):
            _ = a.controlled_step(decay, 2, max_retries=k)
    with assert_raises(error=StepError.no_progress()):
        _ = a.controlled_step(decay, 1)
    assert_equal(a.time(), t)


def test_controlled_callback_failure_after_rejection() raises:
    var start: List[Float64] = [1, -0.0]
    var a = Dopri5(0, start)
    var calls = 0

    def fail_retry(
        t: Float64, y: List[Float64], mut dy: List[Float64]
    ) {mut calls}:
        calls += 1
        decay(t, y, dy)
        if calls == 10:
            dy[0] = nan[.float64]()

    with assert_raises(error=StepError.invalid_derivative(4)):
        _ = a.controlled_step(fail_retry, 4)
    assert_equal(a.time(), Float64(0))
    assert_equal(calls, 10)
    for i in range(len(start)):
        assert_equal(bitcast[.uint64](a.state()[i]), bitcast[.uint64](start[i]))
    with assert_raises(error=StepError.no_trial()):
        a.accept()
    var peak = bitcast[.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    var large: List[Float64] = [peak / 2]
    var b = Dopri5(0, large)
    with assert_raises(error=StepError.arithmetic_failure()):
        _ = b.controlled_step(
            decay, 0.1, absolute_tolerance=peak, relative_tolerance=1
        )
    assert_equal(b.state()[0], large[0])
    with assert_raises(error=StepError.no_trial()):
        b.accept()


def test_dense_step_coefficients_and_no_calls() raises:
    var start = List[Float64](length=17, fill=0)
    var a = Dopri5(0, start)
    var calls = 0

    def counted(
        t: Float64, y: List[Float64], mut dy: List[Float64]
    ) {mut calls}:
        calls += 1
        _tree_system(t, y, dy)

    with assert_raises(error=StepError.no_interval()):
        _ = DenseStep(a)
    _ = a.trial(counted, 1)
    with assert_raises(error=StepError.no_interval()):
        _ = DenseStep(a)
    a.accept()
    var segment = DenseStep(a)
    assert_equal(segment.start_time(), Float64(0))
    assert_equal(segment.end_time(), Float64(1))
    assert_equal(len(segment), 17)
    var den = [1, 2, 6, 3, 24, 12, 8, 4]
    for j in range(129):
        var t = Float64(j) / 128
        var y = segment.value(t)
        for k in range(8):
            var p = 1 if k == 0 else (2 if k == 1 else (3 if k < 4 else 4))
            var x = Float64(1)
            for _ in range(p):
                x *= t
            assert_true(abs(y[k] - x / Float64(den[k])) < 2e-14)
            assert_equal(segment.component(t, k), y[k])
    assert_equal(calls, 7)


def test_dense_step_accuracy_and_ownership() raises:
    var initial: List[Float64] = [1, -0.0]
    for direction in [-1, 1]:
        var previous = Float64(1)
        for k in range(1, 7):
            var a = Dopri5(0, initial)
            var h = Float64(direction) * ldexp(Float64(1), Int32(-k))
            _ = a.trial(oscillator, h)
            a.accept()
            var curve = DenseStep(a)
            var left = curve.value(0)
            var right = curve.value(h)
            for i in range(2):
                assert_equal(
                    bitcast[.uint64](left[i]), bitcast[.uint64](initial[i])
                )
                assert_equal(
                    bitcast[.uint64](right[i]), bitcast[.uint64](a.state()[i])
                )
            var peak = Float64(0)
            for j in range(1, 32):
                var t = h * Float64(j) / 32
                var y = curve.value(t)
                peak = max(peak, abs(y[0] - cos(t)))
                peak = max(peak, abs(y[1] + sin(t)))
            assert_true(peak < previous / 20)
            previous = peak
            var saved = curve.copy()
            _ = a.trial(oscillator, h, reuse_derivative=True)
            with assert_raises(error=StepError.no_interval()):
                _ = DenseStep(a)
            a.accept()
            right[0] = 0
            assert_equal(curve.value(h), saved.value(h))
            assert_true(curve.component(h, 0) > 0.8)


def test_dense_after_controlled_acceptance() raises:
    var initial: List[Float64] = [1]
    var a = Dopri5(0, initial)
    var result = a.controlled_step(
        decay, 4, absolute_tolerance=1e-10, relative_tolerance=1e-10
    )
    assert_equal(result.status, StepStatus.accepted)
    assert_true(result.attempts > 1)
    var segment = DenseStep(a)
    var t = a.time() / 2
    assert_true(abs(segment.component(t, 0) - exp(-t)) < 4e-10)
    for bad in [Float64(-1), a.time() * 2, nan[.float64](), inf[.float64]()]:
        with assert_raises(error=StepError.outside_interval()):
            _ = segment.value(bad)
    for j in [-1, 1, Int.max]:
        with assert_raises(error=StepError.index_out_of_bounds()):
            _ = segment.component(t, j)
    var rejected = a.controlled_step(decay, 5, max_retries=0)
    assert_equal(rejected.status, StepStatus.exhausted)
    with assert_raises(error=StepError.no_interval()):
        _ = DenseStep(a)
    assert_equal(segment.end_time(), a.time())
    assert_equal(segment.component(a.time(), 0), a.state()[0])


def test_dense_step_extreme_clocks_and_coefficients() raises:
    var initial: List[Float64] = [0]
    var peak = bitcast[.float64](UInt64(0x7FEFFFFFFFFFFFFF))

    def constant(t: Float64, y: List[Float64], mut dy: List[Float64]):
        dy[0] = 1

    var a = Dopri5(0, initial)
    _ = a.trial(constant, peak)
    a.accept()
    var line = DenseStep(a)
    var tiny = bitcast[.float64](UInt64(1))
    assert_equal(line.component(tiny, 0), tiny)
    assert_equal(line.component(peak / 2, 0), peak / 2)
    for j in range(1, 64):
        var t = peak * (Float64(j) / 64)
        assert_true(abs(line.component(t, 0) / t - 1) < 8e-16)
    var b = Dopri5(0, initial)
    var calls = 0

    def spike(
        t: Float64, y: List[Float64], mut dy: List[Float64]
    ) {peak, mut calls}:
        calls += 1
        dy[0] = peak if calls == 7 else 0

    _ = b.trial(spike, 1)
    b.accept()
    with assert_raises(error=StepError.arithmetic_failure()):
        _ = DenseStep(b)
    assert_equal(b.state()[0], Float64(0))
    assert_equal(calls, 7)


def test_verlet_reversal_energy_and_reuse() raises:
    var position: List[Float64] = [1, -0.5]
    var velocity: List[Float64] = [0, 0.25]
    var calls = 0

    def counted(t: Float64, q: List[Float64], mut a: List[Float64]) {mut calls}:
        calls += 1
        decay(t, q, a)

    var h = Float64(1) / 64
    var integrator = VelocityVerlet(-0.0, position, velocity, h)
    var fresh = integrator.copy()
    assert_equal(len(integrator), 2)
    assert_equal(integrator.step_size(), h)
    var energy = Float64(1.3125)
    var invariant = energy - (h * h / 4) * 1.25
    for i in range(8192):
        assert_equal(
            integrator.advance(counted, reuse_acceleration=True),
            2 if i == 0 else 1,
        )
        assert_equal(fresh.advance(decay), 2)
        var x2 = Float64(0)
        var v2 = Float64(0)
        for j in range(2):
            var x = integrator.position()[j]
            var v = integrator.velocity()[j]
            assert_equal(x, fresh.position()[j])
            assert_equal(v, fresh.velocity()[j])
            x2 += x * x
            v2 += v * v
        assert_true(abs((x2 + v2) - energy) <= energy * h * h / 3)
        assert_true(abs((1 - h * h / 4) * x2 + v2 - invariant) < 3e-13)
        assert_equal(integrator.time(), Float64(i + 1) * h)
    for _ in range(8192):
        assert_equal(
            integrator.advance(counted, backward=True, reuse_acceleration=True),
            1,
        )
    assert_equal(calls, 16385)
    assert_equal(
        bitcast[.uint64](integrator.time()), bitcast[.uint64](Float64(-0.0))
    )
    for i in range(2):
        assert_true(abs(integrator.position()[i] - position[i]) < 3e-13)
        assert_true(abs(integrator.velocity()[i] - velocity[i]) < 3e-13)


def test_verlet_order_and_forcing_times() raises:
    var q: List[Float64] = [1]
    var v: List[Float64] = [0]
    for sign in [-1, 1]:
        var previous = Float64(1)
        for n in [8, 16, 32, 64, 128, 256]:
            var a = VelocityVerlet(0, q, v, Float64(sign) / Float64(n))
            for _ in range(n):
                _ = a.advance(decay, reuse_acceleration=True)
            var err = max(
                abs(a.position()[0] - cos(Float64(sign))),
                abs(a.velocity()[0] + sin(Float64(sign))),
            )
            if n > 8:
                assert_true(previous / err > 3.9 and previous / err < 4.1)
            previous = err
    var times = List[Float64]()

    def forcing(
        t: Float64, q: List[Float64], mut out_a: List[Float64]
    ) {mut times}:
        times.append(t)
        out_a[0] = t

    var a = VelocityVerlet(2, q, v, 0.1)
    q[0] = 2
    v[0] = 3
    for i in range(100):
        _ = a.advance(forcing, reuse_acceleration=True)
        var t = Float64(i + 1) * 0.1
        assert_true(abs(a.velocity()[0] - (2 * t + t * t / 2)) < 2e-13)
        assert_equal(a.time(), Float64(i + 1).fma(0.1, 2))
    assert_equal(len(times), 101)
    for i in range(101):
        assert_equal(times[i], Float64(i).fma(0.1, 2))
    for _ in range(100):
        _ = a.advance(forcing, backward=True, reuse_acceleration=True)
    assert_equal(a.time(), Float64(2))
    assert_true(abs(a.position()[0] - 1) < 5e-13)
    assert_true(abs(a.velocity()[0]) < 5e-13)


def test_verlet_invalid_data_and_rollback() raises:
    var x: List[Float64] = [1]
    var v: List[Float64] = [-0.0]
    var empty = List[Float64]()
    with assert_raises(error=StepError.empty_state()):
        _ = VelocityVerlet(0, empty, empty, 1)
    with assert_raises(error=StepError.dimension_mismatch()):
        _ = VelocityVerlet(0, x, empty, 1)
    with assert_raises(error=StepError.invalid_step()):
        _ = VelocityVerlet(0, x, v, 0)
    with assert_raises(error=StepError.nonfinite_input()):
        _ = VelocityVerlet(nan[.float64](), x, v, 1)
    var a = VelocityVerlet(0, x, v, 0.125)
    for stage in [1, 2]:
        var calls = 0

        def fail(
            t: Float64, q: List[Float64], mut out_a: List[Float64]
        ) {mut calls, stage}:
            calls += 1
            if calls != stage:
                out_a[0] = 1

        with assert_raises(error=StepError.invalid_derivative(stage)):
            _ = a.advance(fail)
        assert_equal(a.time(), Float64(0))
        assert_equal(a.position()[0], Float64(1))
        assert_equal(bitcast[.uint64](a.velocity()[0]), bitcast[.uint64](v[0]))
    assert_equal(a.advance(decay, reuse_acceleration=True), 2)
    var huge = bitcast[.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    x[0] = huge
    v[0] = huge
    var b = VelocityVerlet(0, x, v, 2)

    def drift(t: Float64, q: List[Float64], mut out_a: List[Float64]):
        out_a[0] = 0

    with assert_raises(error=StepError.arithmetic_failure()):
        _ = b.advance(drift)
    assert_equal(b.position()[0], huge)
    assert_equal(b.time(), Float64(0))
    var stalled = VelocityVerlet(huge, x, v, 1)
    with assert_raises(error=StepError.no_progress()):
        _ = stalled.advance(decay)
    v[0] = inf[.float64]()
    with assert_raises(error=StepError.nonfinite_input()):
        _ = VelocityVerlet(0, x, v, 1)


def test_verlet_tiny_step_and_last_kick_failure() raises:
    var tiny = bitcast[.float64](UInt64(1))
    var peak = bitcast[.float64](UInt64(0x7FEFFFFFFFFFFFFF))

    def strong(t: Float64, x: List[Float64], mut a: List[Float64]) {peak}:
        a[0] = peak

    var x: List[Float64] = [0]
    var v: List[Float64] = [0]
    var a = VelocityVerlet(0, x, v, tiny)
    _ = a.advance(strong)
    assert_equal(a.velocity()[0], peak * tiny)
    assert_equal(a.time(), tiny)
    v[0] = peak / 4
    var b = VelocityVerlet(0, x, v, 1)
    with assert_raises(error=StepError.arithmetic_failure()):
        _ = b.advance(strong)
    assert_equal(b.time(), Float64(0))
    assert_equal(b.velocity()[0], peak / 4)
    assert_equal(b.position()[0], Float64(0))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
