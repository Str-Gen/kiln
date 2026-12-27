from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from std.math import inf
from datastructures import (
    ExplicitStepper,
    StepError,
    ExplicitMethod,
    integrate_n_steps,
)


def ramp(t: Float64, y: List[Float64], mut dy: List[Float64]):
    dy[0] = t


def test_observation_grid_and_reverse() raises:
    var y: List[Float64] = [3]
    for scheme in [
        ExplicitMethod.rk4,
        ExplicitMethod.modified_midpoint,
        ExplicitMethod.cash_karp,
    ]:
        for dt in [Float64(0.1), Float64(-0.1)]:
            var a = ExplicitStepper(0.125, y)
            var seen = 0

            def observe(t: Float64, v: List[Float64]) raises {mut seen, dt}:
                assert_equal(t, Float64(seen).fma(dt, 0.125))
                var oracle = 3 + (t * t - 0.125 * 0.125) * 0.5
                assert_true(
                    abs(v[0] - oracle) <= 1e-13 * max(Float64(1), abs(oracle))
                )
                seen += 1

            var end = integrate_n_steps(
                a, ramp, observe, dt, 1000, method=scheme, substeps=3
            )
            assert_equal(seen, 1001)
            assert_equal(end, Float64(1000).fma(dt, 0.125))
            assert_equal(a.time(), end)


def test_empty_grid_validation_and_stagnation() raises:
    var calls = 0

    def observe(t: Float64, v: List[Float64]) raises {mut calls}:
        calls += 1

    var y: List[Float64] = [2]
    var a = ExplicitStepper(0, y)
    assert_equal(integrate_n_steps(a, ramp, observe, 1, 0), Float64(0))
    assert_equal(calls, 1)
    with assert_raises(contains="invalid_budget"):
        _ = integrate_n_steps(a, ramp, observe, 1, -1)
    with assert_raises(contains="invalid_step"):
        _ = integrate_n_steps(a, ramp, observe, 0, 0)
    with assert_raises(contains="invalid_budget"):
        _ = integrate_n_steps(
            a,
            ramp,
            observe,
            1,
            2,
            method=ExplicitMethod.modified_midpoint,
            substeps=0,
        )
    assert_equal(calls, 1)
    var b = ExplicitStepper(1e30, y)
    with assert_raises(contains="no_progress"):
        _ = integrate_n_steps(b, ramp, observe, 1, 1)
    assert_equal(calls, 2)
    assert_equal(b.state()[0], Float64(2))


def test_observer_failure_commits_only_seen_steps() raises:
    var y: List[Float64] = [0]
    var a = ExplicitStepper[4](0, y)
    var calls = 0

    def observe(t: Float64, v: List[Float64]) raises {mut calls}:
        calls += 1
        if calls == 4:
            raise Error("enough")

    with assert_raises(contains="enough"):
        _ = integrate_n_steps(a, ramp, observe, 1, 30)
    assert_equal(a.time(), Float64(3))
    assert_true(abs(a.state()[0] - 4.5) < 2e-15)
    assert_equal(calls, 4)

    def fail(t: Float64, v: List[Float64], mut dy: List[Float64]):
        dy[0] = inf[.float64]() if t > 4 else t

    with assert_raises(contains="invalid_derivative"):
        _ = integrate_n_steps(a, fail, observe, 1, 10)
    assert_equal(a.time(), Float64(4))
    assert_equal(calls, 6)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
