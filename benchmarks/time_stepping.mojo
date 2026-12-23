"""Separate stage reuse, integration and interpolation costs."""

from std.benchmark import keep, black_box
from std.testing import assert_true, assert_equal
from std.time import perf_counter_ns
from std.math import exp, floor
from std.memory import bitcast
from datastructures import (
    VelocityVerlet,
    DenseStep,
    StepStatus,
    Dopri5,
)
from timing import header, report


def _initial_values(n: Int, variant: Int) -> List[Float64]:
    var state = UInt64(20261222 + 17 * variant)
    var y = List[Float64](capacity=n)
    for _ in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        y.append(Float64(Int(state >> 52) - 2048) / 1024)
    return y^


def _diagonal(t: Float64, y: List[Float64], mut dy: List[Float64]):
    for i in range(len(y)):
        dy[i] = -(1 + Float64(i % 7) / 8) * y[i]


def _digest(a: Dopri5) raises -> Int:
    var y = a.trial_state()
    var error = a.estimate()
    keep(y)
    keep(error)
    return Int(
        floor((y[0] + y[len(y) // 2] + y[len(y) - 1] + error[0]) * 65536 + 0.5)
    )


def _trial(n: Int) raises:
    var y = _initial_values(n, 0)
    var a = Dopri5(0, y)
    for h in [Float64(1) / 16, Float64(-1) / 32]:
        assert_equal(a.trial(_diagonal, h), 7)
        var first = List[Float64]()
        var error = List[Float64]()
        for j in range(n):
            var z = -h * (1 + Float64(j % 7) / 8)
            var ref_value = y[j] * exp(z)
            var z3 = z * z * z
            var allowance = abs(y[j]) * z3 * z3 * 0.0004 + 2e-15
            assert_true(abs(a.trial_state()[j] - ref_value) <= allowance)
            first.append(a.trial_state()[j])
            error.append(a.estimate()[j])
        assert_equal(a.trial(_diagonal, h, reuse_derivative=True), 6)
        for j in range(n):
            assert_equal(a.trial_state()[j], first[j])
            assert_equal(a.estimate()[j], error[j])
    var turns = max(2, min(4096, 65536 // n))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(turns):
            var h = black_box(
                Float64(1) / 16 if i % 2 == 0 else Float64(-1) / 32
            )
            _ = a.trial(_diagonal, h)
            checksum += _digest(a)
        var elapsed = perf_counter_ns() - start
        report("dopri-trial", n, "scalar", sample, turns, elapsed, checksum)
        checksum = 0
        start = perf_counter_ns()
        for i in range(turns):
            var h = black_box(
                Float64(1) / 16 if i % 2 == 0 else Float64(-1) / 32
            )
            _ = a.trial(_diagonal, h, reuse_derivative=True)
            checksum += _digest(a)
        elapsed = perf_counter_ns() - start
        report("dopri-trial", n, "cache", sample, turns, elapsed, checksum)
        checksum = 0
        start = perf_counter_ns()
        for i in range(turns):
            var h = black_box(
                Float64(1) / 16 if i % 2 == 0 else Float64(-1) / 32
            )
            var fresh = Dopri5(0, y)
            _ = fresh.trial(_diagonal, h)
            checksum += _digest(fresh)
        elapsed = perf_counter_ns() - start
        report("dopri-trial", n, "rebuild", sample, turns, elapsed, checksum)
        checksum = 0
        start = perf_counter_ns()
        for i in range(turns):
            var fresh = Dopri5(Float64(i % 2), y)
            keep(fresh)
            checksum += len(fresh) + Int(fresh.time())
        elapsed = perf_counter_ns() - start
        report("dopri-trial", n, "construct", sample, turns, elapsed, checksum)


def _control_step(mode: Int, v: Int) -> Float64:
    var h = Float64(1.5) if v == 0 else Float64(1)
    return h / 64 if mode == 0 else h


def _control(n: Int, mode: Int, work: StringSpan) raises:
    var inputs = List[List[Float64]]()
    var budget = 8 if mode == 2 else 0
    for v in range(2):
        var y = _initial_values(n, v)
        var a = Dopri5(0, y)
        var trial = a.controlled_step(
            _diagonal, _control_step(mode, v), max_retries=budget
        )
        assert_equal(trial.evaluations, 1 + 6 * trial.attempts)
        if mode == 1:
            assert_equal(trial.status, StepStatus.exhausted)
            assert_equal(a.time(), Float64(0))
            for j in range(n):
                assert_equal(
                    bitcast[.uint64](a.state()[j]), bitcast[.uint64](y[j])
                )
        else:
            assert_equal(trial.status, StepStatus.accepted)
            assert_equal(trial.attempts > 1, mode == 2)
            for j in range(n):
                var z = -a.time() * (1 + Float64(j % 7) / 8)
                var z3 = z * z * z
                var bound = abs(y[j]) * z3 * z3 * 0.0005 + 2e-15
                assert_true(abs(a.state()[j] - y[j] * exp(z)) <= bound)
        inputs.append(y^)
    var turns = max(2, min(1024, 32768 // n))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(turns):
            var v = black_box(i % 2)
            var a = Dopri5(0, inputs[v])
            var result = a.controlled_step(
                _diagonal, _control_step(mode, v), max_retries=budget
            )
            keep(result)
            keep(a.state())
            checksum += result.attempts + Int(
                floor((a.time() + a.state()[n // 2]) * 1024 + 0.5)
            )
        var elapsed = perf_counter_ns() - start
        report(work, n, "scalar", sample, turns, elapsed, checksum)


def _query_sum(values: List[Float64]) -> Int:
    keep(values)
    return Int(
        floor(
            (values[0] + values[len(values) // 2] + values[len(values) - 1])
            * 65536
            + 0.5
        )
    )


def _dense(n: Int) raises:
    var y = _initial_values(n, 0)
    var a = Dopri5(0, y)
    var h = Float64(1) / 16
    _ = a.trial(_diagonal, h)
    a.accept()
    var curve = DenseStep(a)
    for k in range(33):
        var t = h * Float64(k) / 32
        var state = curve.value(t)
        var rebuilt = DenseStep(a).value(t)
        for j in range(n):
            var rate = 1 + Float64(j % 7) / 8
            var expected = y[j] * exp(-t * rate)
            var z = rate * h
            var bound = abs(y[j]) * z * z * z * z * z * 0.001 + 2e-15
            assert_true(abs(state[j] - expected) <= bound)
            assert_equal(state[j], curve.component(t, j))
            assert_equal(state[j], rebuilt[j])
    var turns = max(32, min(4096, 65536 // n))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(turns):
            var t = black_box(h * Float64(1 + i % 31) / 32)
            checksum += _query_sum(curve.value(t))
        var elapsed = perf_counter_ns() - start
        report("dense-query", n, "scalar", sample, turns, elapsed, checksum)
        checksum = 0
        start = perf_counter_ns()
        for i in range(turns):
            var t = black_box(h * Float64(1 + i % 31) / 32)
            keep(a)
            checksum += _query_sum(DenseStep(a).value(t))
        elapsed = perf_counter_ns() - start
        report("dense-query", n, "rebuild", sample, turns, elapsed, checksum)
        checksum = 0
        start = perf_counter_ns()
        for _ in range(turns):
            keep(a)
            var built = DenseStep(a)
            keep(built)
            checksum += len(built)
        elapsed = perf_counter_ns() - start
        report("dense-query", n, "construct", sample, turns, elapsed, checksum)
        checksum = 0
        start = perf_counter_ns()
        for i in range(turns):
            var t = black_box(h * Float64(1 + i % 31) / 32)
            checksum += Int(floor(curve.component(t, i % n) * 65536 + 0.5))
        elapsed = perf_counter_ns() - start
        report("dense-query", n, "component", sample, turns, elapsed, checksum)


def _spring(t: Float64, x: List[Float64], mut a: List[Float64]):
    for i in range(len(x)):
        a[i] = -x[i]


def _phase_sum(q: VelocityVerlet) -> Int:
    var x = q.position()
    var v = q.velocity()
    keep(x)
    keep(v)
    return Int(floor((x[0] + x[len(x) // 2] + v[len(v) - 1]) * 4096 + 0.5))


def _verlet(n: Int, reverse: Bool, work: StringSpan) raises:
    var x = _initial_values(n, Int(reverse))
    var v = _initial_values(n, 2 + Int(reverse))
    var turns = 2 * max(8, min(2048, 32768 // n))
    var h = Float64(1) / 64
    var a = VelocityVerlet(0, x, v, h)
    var b = a.copy()
    for i in range(turns):
        var back = reverse and i >= turns // 2
        assert_equal(
            a.advance(_spring, backward=back, reuse_acceleration=True),
            2 if i == 0 else 1,
        )
        assert_equal(b.advance(_spring, backward=back), 2)
        for j in range(n):
            var q = a.position()[j]
            var speed = a.velocity()[j]
            assert_equal(q, b.position()[j])
            assert_equal(speed, b.velocity()[j])
            var factor = 1 - h * h / 4
            var expected = factor * x[j] * x[j] + v[j] * v[j]
            assert_true(
                abs((factor * q * q + speed * speed) - expected)
                <= 5e-13 * max(Float64(1), expected)
            )
            if reverse and i == turns - 1:
                assert_true(abs(q - x[j]) < 4e-13 and abs(speed - v[j]) < 4e-13)
    for sample in range(-2, 7):
        var cached = VelocityVerlet(0, x, v, h)
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(turns):
            _ = cached.advance(
                _spring,
                backward=reverse and i >= turns // 2,
                reuse_acceleration=True,
            )
            checksum += _phase_sum(cached)
        var elapsed = perf_counter_ns() - start
        report(work, n, "scalar", sample, turns, elapsed, checksum)
        var recomputed = VelocityVerlet(0, x, v, h)
        checksum = 0
        start = perf_counter_ns()
        for i in range(turns):
            _ = recomputed.advance(
                _spring, backward=reverse and i >= turns // 2
            )
            checksum += _phase_sum(recomputed)
        elapsed = perf_counter_ns() - start
        report(work, n, "uncached", sample, turns, elapsed, checksum)
        checksum = 0
        start = perf_counter_ns()
        for i in range(turns):
            var fresh = VelocityVerlet(Float64(i % 2), x, v, h)
            keep(fresh)
            checksum += len(fresh) + Int(fresh.time())
        elapsed = perf_counter_ns() - start
        report(work, n, "construct", sample, turns, elapsed, checksum)


def main() raises:
    header()
    for n in [1, 2, 7, 32, 257, 4096]:
        _trial(n)
    for n in [1, 2, 7, 32, 257, 4096]:
        _control(n, 0, "control-accepted")
        _control(n, 1, "control-rejected")
        _control(n, 2, "control-retried")
    for n in [1, 2, 7, 32, 257, 4096]:
        _dense(n)
    for n in [1, 2, 7, 32, 257, 4096]:
        _verlet(n, False, "verlet-forward")
        _verlet(n, True, "verlet-reverse")
