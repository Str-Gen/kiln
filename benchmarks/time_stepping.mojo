"""Separate stage reuse, integration and interpolation costs."""

from std.benchmark import keep, black_box
from std.testing import assert_true, assert_equal
from std.time import perf_counter_ns
from std.math import exp, floor
from std.memory import bitcast
from datastructures import (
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


def main() raises:
    header()
    for n in [1, 2, 7, 32, 257, 4096]:
        _trial(n)
